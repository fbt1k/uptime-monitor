package io.github.fbt1k.monitor.repo;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import io.github.fbt1k.monitor.model.MonitoredApp;

public interface MonitoredAppRepository extends JpaRepository<MonitoredApp, Long> {
    List<MonitoredApp> findByEnabledTrue();
    boolean existsByName(String name);
}