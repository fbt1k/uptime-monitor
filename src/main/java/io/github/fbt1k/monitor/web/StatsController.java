package io.github.fbt1k.monitor.web;

import io.github.fbt1k.monitor.repo.AvailabilityJdbcRepository;
import io.github.fbt1k.monitor.service.StatsService;
import io.github.fbt1k.monitor.web.dto.AppAvailability;
import io.github.fbt1k.monitor.web.dto.AppDowntimes;
import io.github.fbt1k.monitor.web.dto.UptimeStats;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.List;

/** Статистика доступности. Параметры from/to - Instant в формате ISO-8601 (например 2026-12-13T00:00:00Z). */
@RestController
@RequestMapping("/api/stats")
public class StatsController {

    private final StatsService stats;
    private final AvailabilityJdbcRepository report;

    public StatsController(StatsService stats, AvailabilityJdbcRepository report) {
        this.stats = stats;
        this.report = report;
    }

    @GetMapping("/uptime")
    public List<UptimeStats> uptime(@RequestParam Instant from, @RequestParam Instant to,
                                    @RequestParam(required = false) Long appId) {
        return stats.uptime(from, to, appId);
    }

    @GetMapping("/downtimes")
    public List<AppDowntimes> downtimes(@RequestParam Instant from, @RequestParam Instant to,
                                        @RequestParam(required = false) Long appId) {
        return stats.downtimes(from, to, appId);
    }

    /** Сводный отчёт по всем приложениям: расчёт выполняет хранимая функция БД (JdbcTemplate). */
    @GetMapping("/report")
    public List<AppAvailability> report(@RequestParam Instant from, @RequestParam Instant to) {
        if (!from.isBefore(to)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "'from' must be earlier than 'to'");
        }
        return report.report(from, to);
    }
}
