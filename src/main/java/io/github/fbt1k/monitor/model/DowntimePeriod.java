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
@Table(name = "downtime_periods")
public class DowntimePeriod {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "app_id")
    private MonitoredApp app;

    @Column(name = "started_at", nullable = false)
    private Instant startedAt;

    /** null - период ещё не закрыт (сервис недоступен прямо сейчас). */
    @Column(name = "ended_at")
    private Instant endedAt;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private FailureReason reason;

    protected DowntimePeriod() {}

    public DowntimePeriod(MonitoredApp app, Instant startedAt, FailureReason reason) {
        this.app = app;
        this.startedAt = startedAt;
        this.reason = reason;
    }

    public Long getId() { return id; }
    public MonitoredApp getApp() { return app; }
    public Instant getStartedAt() { return startedAt; }
    public Instant getEndedAt() { return endedAt; }
    public FailureReason getReason() { return reason; }
    public void setEndedAt(Instant endedAt) { this.endedAt = endedAt; }
}
