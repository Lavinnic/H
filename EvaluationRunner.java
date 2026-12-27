package com.lumi.platform.aieval.service;

import com.lumi.platform.aieval.domain.DatasetVersion;
import com.lumi.platform.aieval.domain.EvaluationCase;
import com.lumi.platform.aieval.domain.EvaluationRun;
import com.lumi.platform.aieval.repository.DatasetVersionRepository;
import com.lumi.platform.security.tenant.TenantContext;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.UUID;

/**
 * Runs evaluation model calls outside DB transactions. Durable state changes
 * happen through EvaluationRunPersistenceService's short, proxied transactions.
 */
@Service
public class EvaluationRunner {
    private static final Logger log = LoggerFactory.getLogger(EvaluationRunner.class);

    private final DatasetVersionRepository versionRepository;
    private final DatasetService datasetService;
    private final ModelInvoker modelInvoker;
    private final EvaluationScoringService scoringService;
    private final RegressionDetectionService regressionService;
    private final EvaluationRunPersistenceService persistence;

    public EvaluationRunner(DatasetVersionRepository versionRepository,
                            DatasetService datasetService,
                            ModelInvoker modelInvoker,
                            EvaluationScoringService scoringService,
                            RegressionDetectionService regressionService,
                            EvaluationRunPersistenceService persistence) {
        this.versionRepository = versionRepository;
        this.datasetService = datasetService;
        this.modelInvoker = modelInvoker;
        this.scoringService = scoringService;
        this.regressionService = regressionService;
        this.persistence = persistence;
    }

    public UUID run(String tenantId, UUID datasetVersionId, UUID modelId, UUID promptVersionId,
                    String thresholdConfigJson, String startedBy) {
        try (TenantContext.TenantScope ignored = TenantContext.openTenantScope(tenantId)) {
            DatasetVersion version = versionRepository.findById(datasetVersionId)
                    .orElseThrow(() -> new IllegalArgumentException("Dataset version not found"));
            if (version.getTenantId() != null && !tenantId.equals(version.getTenantId())) {
                throw new SecurityException("Dataset version belongs to another tenant");
            }

            List<EvaluationCase> cases = datasetService.casesOf(version.getId());
            for (EvaluationCase evaluationCase : cases) {
                if (evaluationCase.getTenantId() != null && !tenantId.equals(evaluationCase.getTenantId())) {
                    throw new SecurityException("Evaluation case belongs to another tenant");
                }
            }
            if (cases.isEmpty()) throw new IllegalStateException("Evaluation dataset contains no cases");
            if (version.getCaseCount() != cases.size()) {
                throw new IllegalStateException("Dataset version case count does not match its stored cases");
            }

            EvaluationRun run = persistence.begin(tenantId, version.getId(), modelId,
                    promptVersionId, cases.size(), thresholdConfigJson, startedBy);
            UUID runId = run.getId();

            try {
                persistence.markRunning(tenantId, runId);
                for (EvaluationCase evaluationCase : cases) {
                    ModelInvoker.InvocationOutcome outcome;
                    double score;
                    boolean passed;
                    try {
                        // Important: no transaction is opened around this external/model call.
                        outcome = modelInvoker.invoke(tenantId, modelId, promptVersionId,
                                evaluationCase.getInputPayload(), runId);
                        score = scoringService.score(evaluationCase.getExpectedOutput(), outcome.outputJson());
                        passed = scoringService.passes(score, evaluationCase.getTagsJson());
                    } catch (Exception modelOrScoringFailure) {
                        String errorType = modelOrScoringFailure.getClass().getSimpleName();
                        log.warn("Evaluation case failed run={} case={} errorType={}",
                                runId, evaluationCase.getId(), errorType);
                        persistence.persistResult(tenantId, runId, evaluationCase.getId(),
                                null, 0.0, false, null, null, null, null, null, errorType);
                        continue;
                    }

                    // Persist separately so a DB fault is not misreported as a model failure.
                    persistence.persistResult(tenantId, runId, evaluationCase.getId(),
                            outcome.outputJson(), score, passed, outcome.latencyMs(),
                            outcome.inputTokens(), outcome.outputTokens(), outcome.costMicros(),
                            outcome.hallucinationSignal(), null);
                }

                String aggregate = scoringService.aggregate(runId);
                boolean regression = regressionService.detect(tenantId, runId, modelId,
                        promptVersionId, thresholdConfigJson);
                persistence.finish(tenantId, runId, aggregate, regression);
                return runId;
            } catch (RuntimeException failure) {
                try {
                    persistence.fail(tenantId, runId);
                } catch (RuntimeException markingFailure) {
                    failure.addSuppressed(markingFailure);
                }
                throw failure;
            }
        }
    }

    public interface ModelInvoker {
        InvocationOutcome invoke(String tenantId, UUID modelId, UUID promptVersionId,
                                 String inputJson, UUID runId);

        record InvocationOutcome(String outputJson, long latencyMs, Integer inputTokens,
                                Integer outputTokens, Long costMicros, Double hallucinationSignal) {}
    }
}
