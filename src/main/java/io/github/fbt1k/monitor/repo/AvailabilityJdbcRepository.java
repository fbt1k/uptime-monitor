package io.github.fbt1k.monitor.repo;

import io.github.fbt1k.monitor.web.dto.AppAvailability;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;

/**
 * Доступ к данным через JdbcTemplate: вызов хранимой функции availability_report.
 * Расчёт выполняет СУБД, приложение только передаёт параметры и отображает строки результата.
 */
@Repository
public class AvailabilityJdbcRepository {

    private final JdbcTemplate jdbc;

    public AvailabilityJdbcRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<AppAvailability> report(Instant from, Instant to) {
        OffsetDateTime f = from.atOffset(ZoneOffset.UTC);
        OffsetDateTime t = to.atOffset(ZoneOffset.UTC);
        return jdbc.query(
                "SELECT app_id, app_name, uptime_percent, incidents FROM availability_report(?, ?)",
                (rs, i) -> new AppAvailability(
                        rs.getLong("app_id"),
                        rs.getString("app_name"),
                        rs.getBigDecimal("uptime_percent"),
                        rs.getLong("incidents")),
                f, t);
    }
}
