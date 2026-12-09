package io.github.fbt1k.monitor.model;
import java.time.Instant;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

@Entity
@Table(name = "health_checks")
public class HealthCheck {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "app_id")
    private MonitoredApp app;

    @Column(name = "checked_at", nullable = false)
    private Instant checkedAt;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private CheckStatus status;

    @Column(name = "http_code")
    private Integer httpCode;

    @Column(name = "response_time_ms")
    private Long responseTimeMs;

    @Enumerated(EnumType.STRING)
    @Column(name = "failure_reason")
    private FailureReason failureReason;

    @Column(name = "error_message")
    private String errorMessage;

    protected HealthCheck() {}

    public HealthCheck(MonitoredApp app, Instant checkedAt, CheckStatus status, Integer httpCode,
                       Long responseTimeMs, FailureReason failureReason, String errorMessage) {
        this.app = app;
        this.checkedAt = checkedAt;
        this.status = status;
        this.httpCode = httpCode;
        this.responseTimeMs = responseTimeMs;
        this.failureReason = failureReason;
        this.errorMessage = errorMessage == null ? null
                : errorMessage.substring(0, Math.min(errorMessage.length(), 500));
    }

    public Long getId() { return id; }
    public MonitoredApp getApp() { return app; }
    public Instant getCheckedAt() { return checkedAt; }
    public CheckStatus getStatus() { return status; }
    public Integer getHttpCode() { return httpCode; }
    public Long getResponseTimeMs() { return responseTimeMs; }
    public FailureReason getFailureReason() { return failureReason; }
    public String getErrorMessage() { return errorMessage; }
}
