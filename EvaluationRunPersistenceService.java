package com.lumi.platform.aieval.service;

import com.lumi.platform.aieval.domain.EvaluationResult;
import com.lumi.platform.aieval.domain.EvaluationRun;
import com.lumi.platform.aieval.repository.EvaluationResultRepository;
import com.lumi.platform.aieval.repository.EvaluationRunRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

/**
 * Transaction boundary for durable evaluation state. Kept in a separate Spring
 * bean so calls from EvaluationRunner cross the transactional proxy reliably.
 * No method here performs network or model I/O.
 */
@Service
public class EvaluationRunPersistenceService {
    private final EvaluationRunRepository runRepository;
    private final EvaluationResultRepository resultRepository;

    public EvaluationRunPersistenceService(EvaluationRunRepository runRepository,
                                          EvaluationResultRepository resultRepository) {
        this.runRepository = runRepository;
        this.resultRepository = resultRepository;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public EvaluationRun begin(String tenantId, UUID datasetVersionId, UUID modelId,
                               UUID promptVersionId, int totalCases, String thresholdConfigJson,
                               String startedBy) {
        if (tenantId == null || tenantId.isBlank()) throw new IllegalArgumentException("Tenant is required");
        if (totalCases < 0) throw new IllegalArgumentException("totalCases cannot be negative");
        return runRepository.save(EvaluationRun.begin(
                tenantId, datasetVersionId, modelId, promptVersionId,
                totalCases, thresholdConfigJson, startedBy));
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void markRunning(String tenantId, UUID runId) {
        EvaluationRun run = requireRun(tenantId, runId);
        run.markRunning();
        runRepository.save(run);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void persistResult(String tenantId, UUID runId, UUID caseId, String output,
                              double score, boolean passed, Long latencyMs,
                              Integer inputTokens, Integer outputTokens, Long costMicros,
                              Double hallucination, String errorType) {
        EvaluationRun run = requireRun(tenantId, runId);
        resultRepository.save(EvaluationResult.record(
                runId, caseId, tenantId, output, score, passed,
                latencyMs, inputTokens, outputTokens, costMicros, hallucination, errorType));
        run.recordCase(errorType == null);
        runRepository.save(run);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void finish(String tenantId, UUID runId, String aggregateJson, boolean regressionDetected) {
        EvaluationRun run = requireRun(tenantId, runId);
        run.complete(aggregateJson, regressionDetected);
        runRepository.save(run);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void fail(String tenantId, UUID runId) {
        EvaluationRun run = requireRun(tenantId, runId);
        run.fail();
        runRepository.save(run);
    }

    private EvaluationRun requireRun(String tenantId, UUID runId) {
        if (tenantId == null || tenantId.isBlank()) throw new IllegalArgumentException("Tenant is required");
        return runRepository.findByTenantIdAndId(tenantId, runId)
                .orElseThrow(() -> new IllegalStateException("Evaluation run not found for tenant"));
    }
}
