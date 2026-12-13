package io.github.fbt1k.monitor.web;

import java.time.Instant;
import java.util.List;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import io.github.fbt1k.monitor.service.StatsService;
import io.github.fbt1k.monitor.web.dto.AppDowntimes;
import io.github.fbt1k.monitor.web.dto.UptimeStats;

/** Эндпоинты статистики доступности и периодов недоступности (роли ADMIN и USER). */
@RestController
@RequestMapping("/api/stats")
public class StatsController {

    private final StatsService stats;

    public StatsController(StatsService stats) {
        this.stats = stats;
    }

    @GetMapping("/uptime")
    public List<UptimeStats> uptime(
            @RequestParam Instant from,
            @RequestParam Instant to,
            @RequestParam(required = false) Long appId) {
        return stats.uptime(from, to, appId);
    }

    @GetMapping("/downtimes")
    public List<AppDowntimes> downtimes(
            @RequestParam Instant from,
            @RequestParam Instant to,
            @RequestParam(required = false) Long appId) {
        return stats.downtimes(from, to, appId);
    }
}
