package io.github.fbt1k.monitor.repo;
import org.springframework.data.jpa.repository.JpaRepository;

import io.github.fbt1k.monitor.model.HealthCheck;

public interface HealthCheckRepository extends JpaRepository<HealthCheck, Long> {
}
