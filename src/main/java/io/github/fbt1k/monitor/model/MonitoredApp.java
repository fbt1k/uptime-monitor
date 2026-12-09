package io.github.fbt1k.monitor.model;
import java.time.Instant;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
@Entity
@Table(name = "apps")
public class MonitoredApp {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    
    @Column(nullable = false, unique = true)
    private String name;

    @Column(name = "health_url", nullable = false)
    private String healthUrl;

    @Column(nullable = false)
    private boolean enabled = true;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    protected MonitoredApp() {}

    public MonitoredApp(String name, String healthUrl) {
        this.name = name;
        this.healthUrl = healthUrl;
    }

    public Long getId() { return id; }
    public String getName() { return name; }
    public String getHealthUrl() { return healthUrl; }
    public boolean isEnabled() { return enabled; }
    public Instant getCreatedAt() { return createdAt; }
    public void setEnabled(boolean enabled) { this.enabled = enabled; }
}
