package com.lumi.platform.aieval.service;

import com.lumi.platform.aieval.domain.EvaluationResult;
import com.lumi.platform.aieval.domain.EvaluationRun;
import com.lumi.platform.aieval.repository.EvaluationResultRepository;
import com.lumi.platform.aieval.repository.EvaluationRunRepository;
import com.lumi.platform.aimodels.domain.PromptVersion;
import com.lumi.platform.aimodels.service.PromptTemplateService;
import com.lumi.platform.security.tenant.TenantContext;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

/** Shadow evaluation. The long-running model execution is never wrapped in a DB transaction. */
@Service
public class ProductionShadowEvaluator {
    private static final Logger log = LoggerFactory.getLogger(ProductionShadowEvaluator.class);

    private final EvaluationRunner runner;
    private final EvaluationRunRepository runRepository;
    private final EvaluationResultRepository resultRepository;
    private final PromptTemplateService promptTemplateService;

    public ProductionShadowEvaluator(EvaluationRunner runner,
                                     EvaluationRunRepository runRepository,
                                     EvaluationResultRepository resultRepository,
                                     PromptTemplateService promptTemplateService) {
        this.runner = runner;
        this.runRepository = runRepository;
        this.resultRepository = resultRepository;
        this.promptTemplateService = promptTemplateService;
    }

    /**
     * Kick off a shadow run. No @Transactional annotation is intentional: the
     * model calls can be slow and the runner commits state in short transactions.
     */
    public UUID startShadowRun(String tenantId, UUID datasetVersionId, UUID modelId,
                               String candidatePromptKey, String startedBy) {
        try (TenantContext.TenantScope ignored = TenantContext.openTenantScope(tenantId)) {
            PromptVersion active = promptTemplateService.findActive(tenantId, candidatePromptKey)
                    .orElseThrow(() -> new IllegalStateException("No active prompt for " + candidatePromptKey));
            UUID runId = runner.run(tenantId, datasetVersionId, modelId, active.getId(),
                    null, "shadow:" + startedBy);
            log.info("Shadow run completed tenant={} prompt={} runId={}", tenantId, candidatePromptKey, runId);
            return runId;
        }
    }

    @Transactional(readOnly = true)
    public Comparison compare(UUID runIdA, UUID runIdB) {
        String tenantId = TenantContext.requireTenantId();
        EvaluationRun a = runRepository.findByTenantIdAndId(tenantId, runIdA).orElseThrow();
        EvaluationRun b = runRepository.findByTenantIdAndId(tenantId, runIdB).orElseThrow();
        double avgA = resultRepository.findByRunIdOrderByCreatedAtAsc(a.getId()).stream()
                .mapToDouble(EvaluationResult::getScore).average().orElse(0);
        double avgB = resultRepository.findByRunIdOrderByCreatedAtAsc(b.getId()).stream()
                .mapToDouble(EvaluationResult::getScore).average().orElse(0);
        boolean regression = avgA - avgB > 0.05;
        return new Comparison(avgA, avgB, regression);
    }

    public record Comparison(double baselineScore, double candidateScore, boolean regression) {}
}
