package com.lumi.platform.security.tenant;

import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;

import javax.sql.DataSource;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.sql.SQLFeatureNotSupportedException;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.logging.Logger;

/**
 * PostgreSQL RLS connection guard.
 *
 * The tenant is stored at session scope on checkout (not with SET LOCAL, whose
 * value can disappear immediately when the connection is in autocommit mode).
 * The value is reset before a pooled connection is returned. If reset fails,
 * the physical connection is aborted rather than knowingly returned dirty.
 */
@Configuration
public class TenantAwareConnectionInitializer {

    private static final String SET_TENANT_SQL = "SELECT set_config('app.tenant_id', ?, false)";

    @Bean
    @Primary
    @ConfigurationProperties("spring.datasource.hikari")
    public HikariConfig hikariConfig(DataSourceProperties properties) {
        HikariConfig config = new HikariConfig();
        config.setJdbcUrl(properties.getUrl());
        config.setUsername(properties.getUsername());
        config.setPassword(properties.getPassword());
        if (properties.getDriverClassName() != null) {
            config.setDriverClassName(properties.getDriverClassName());
        }
        return config;
    }

    @Bean
    @Primary
    public DataSource dataSource(HikariConfig hikariConfig) {
        return new TenantAwareDataSource(new HikariDataSource(hikariConfig));
    }

    static final class TenantAwareDataSource implements DataSource {
        private final DataSource delegate;

        TenantAwareDataSource(DataSource delegate) {
            this.delegate = delegate;
        }

        @Override
        public Connection getConnection() throws SQLException {
            return configure(delegate.getConnection());
        }

        @Override
        public Connection getConnection(String username, String password) throws SQLException {
            return configure(delegate.getConnection(username, password));
        }

        private Connection configure(Connection connection) throws SQLException {
            String tenant = TenantContext.getTenantId();
            String scopedTenant = tenant == null ? "" : tenant.trim();
            if (scopedTenant.length() > 128) {
                closeQuietly(connection);
                throw new SQLException("Tenant identifier exceeds the configured limit");
            }
            try {
                setTenant(connection, scopedTenant);
                return guardedConnection(connection);
            } catch (SQLException failure) {
                // The SET may have reached PostgreSQL before a later JDBC error.
                // Abort rather than risk returning a tenant-tagged connection to the pool.
                abortQuietly(connection, failure);
                throw failure;
            }
        }

        private static void setTenant(Connection connection, String tenant) throws SQLException {
            try (PreparedStatement statement = connection.prepareStatement(SET_TENANT_SQL)) {
                statement.setString(1, tenant);
                statement.execute();
            }
        }

        private static Connection guardedConnection(Connection delegate) {
            AtomicBoolean closed = new AtomicBoolean(false);
            return (Connection) Proxy.newProxyInstance(
                    Connection.class.getClassLoader(),
                    new Class<?>[]{Connection.class},
                    (proxy, method, args) -> {
                        String name = method.getName();
                        if (method.getDeclaringClass() == Object.class) {
                            return switch (name) {
                                case "equals" -> proxy == (args == null ? null : args[0]);
                                case "hashCode" -> System.identityHashCode(proxy);
                                case "toString" -> "TenantAwareConnection[pooled]";
                                default -> method.invoke(delegate, args);
                            };
                        }
                        if ("close".equals(name) && method.getParameterCount() == 0) {
                            if (closed.compareAndSet(false, true)) {
                                resetAndClose(delegate);
                            }
                            return null;
                        }
                        if ("isClosed".equals(name) && method.getParameterCount() == 0 && closed.get()) {
                            return true;
                        }
                        if ("unwrap".equals(name) && args != null && args.length == 1) {
                            Class<?> requested = (Class<?>) args[0];
                            if (requested.isInstance(proxy)) return requested.cast(proxy);
                            throw new SQLException("Unwrapping the tenant-guarded connection is disabled");
                        }
                        if ("isWrapperFor".equals(name) && args != null && args.length == 1) {
                            return ((Class<?>) args[0]).isInstance(proxy);
                        }
                        try {
                            return method.invoke(delegate, args);
                        } catch (InvocationTargetException e) {
                            throw e.getCause();
                        }
                    });
        }

        private static void resetAndClose(Connection connection) throws SQLException {
            SQLException resetFailure = null;
            try {
                // Closing a JDBC connection with an unfinished transaction would
                // roll it back anyway. Do that explicitly so the reset persists.
                if (!connection.getAutoCommit()) {
                    connection.rollback();
                    connection.setAutoCommit(true);
                }
                setTenant(connection, "");
            } catch (SQLException failure) {
                resetFailure = failure;
            }

            if (resetFailure != null) {
                try {
                    // Do not return a connection with an uncertain RLS context to the pool.
                    connection.abort(Runnable::run);
                } catch (Exception abortFailure) {
                    resetFailure.addSuppressed(abortFailure);
                    closeQuietly(connection);
                }
                throw resetFailure;
            }
            connection.close();
        }

        private static void closeQuietly(Connection connection) {
            try {
                connection.close();
            } catch (SQLException ignored) {
                // Preserve the initialization/reset error that caused cleanup.
            }
        }

        private static void abortQuietly(Connection connection, SQLException cause) {
            try {
                connection.abort(Runnable::run);
            } catch (Exception abortFailure) {
                cause.addSuppressed(abortFailure);
                closeQuietly(connection);
            }
        }

        @Override public java.io.PrintWriter getLogWriter() throws SQLException { return delegate.getLogWriter(); }
        @Override public void setLogWriter(java.io.PrintWriter out) throws SQLException { delegate.setLogWriter(out); }
        @Override public void setLoginTimeout(int seconds) throws SQLException { delegate.setLoginTimeout(seconds); }
        @Override public int getLoginTimeout() throws SQLException { return delegate.getLoginTimeout(); }
        @Override public Logger getParentLogger() throws SQLFeatureNotSupportedException { return delegate.getParentLogger(); }
        @Override public <T> T unwrap(Class<T> iface) throws SQLException {
            if (iface.isInstance(this)) return iface.cast(this);
            throw new SQLException("Unwrapping the tenant-guarded DataSource is disabled");
        }
        @Override public boolean isWrapperFor(Class<?> iface) { return iface.isInstance(this); }
    }
}
