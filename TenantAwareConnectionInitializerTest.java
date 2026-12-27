package com.lumi.platform.security.tenant;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class TenantAwareConnectionInitializerTest {
    @AfterEach
    void clearContext() {
        TenantContext.clear();
    }

    @Test
    void initializesTenantWithBoundParameterAndClearsItBeforeClose() throws Exception {
        Connection physical = mock(Connection.class);
        PreparedStatement statement = mock(PreparedStatement.class);
        DataSource delegate = mock(DataSource.class);
        when(delegate.getConnection()).thenReturn(physical);
        when(physical.prepareStatement(anyString())).thenReturn(statement);
        when(physical.getAutoCommit()).thenReturn(true);

        TenantContext.setTenantId("tenant-a");
        DataSource guarded = new TenantAwareConnectionInitializer.TenantAwareDataSource(delegate);
        Connection connection = guarded.getConnection();
        connection.close();
        var order = inOrder(physical, statement);
        order.verify(physical).prepareStatement("SELECT set_config('app.tenant_id', ?, false)");
        order.verify(statement).setString(1, "tenant-a");
        order.verify(statement).execute();
        order.verify(physical).prepareStatement("SELECT set_config('app.tenant_id', ?, false)");
        order.verify(statement).setString(1, "");
        order.verify(statement).execute();
        order.verify(physical).close();
    }

    @Test
    void tenantScopeRestoresPreviousContextAndRefusesCrossTenantSwitch() {
        TenantContext.setTenantId("tenant-a");
        org.assertj.core.api.Assertions.assertThatThrownBy(() -> TenantContext.openTenantScope("tenant-b"))
                .isInstanceOf(IllegalStateException.class);
        try (TenantContext.TenantScope ignored = TenantContext.openTenantScope("tenant-a")) {
            org.assertj.core.api.Assertions.assertThat(TenantContext.requireTenantId()).isEqualTo("tenant-a");
        }
        org.assertj.core.api.Assertions.assertThat(TenantContext.requireTenantId()).isEqualTo("tenant-a");
    }

    @Test
    void missingTenantUsesAnEmptyFailClosedDatabaseContext() throws SQLException {
        Connection physical = mock(Connection.class);
        PreparedStatement statement = mock(PreparedStatement.class);
        DataSource delegate = mock(DataSource.class);
        when(delegate.getConnection()).thenReturn(physical);
        when(physical.prepareStatement(anyString())).thenReturn(statement);
        when(physical.getAutoCommit()).thenReturn(true);

        TenantContext.clear();
        Connection connection = new TenantAwareConnectionInitializer.TenantAwareDataSource(delegate).getConnection();
        connection.close();
        verify(statement, times(2)).setString(1, "");
    }
}
