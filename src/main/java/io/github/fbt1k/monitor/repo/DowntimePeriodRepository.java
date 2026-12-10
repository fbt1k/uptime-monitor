package io.github.fbt1k.monitor.repo;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import io.github.fbt1k.monitor.model.DowntimePeriod;

public interface DowntimePeriodRepository extends JpaRepository<DowntimePeriod, Long> {

    Optional<DowntimePeriod> findFirstByAppIdAndEndedAtIsNull(Long appId);

    /** Периоды недоступности приложения, пересекающиеся с интервалом [from, to]. */
    @Query("""
            select d from DowntimePeriod d
            where d.app.id = :appId
              and d.startedAt < :to
              and (d.endedAt is null or d.endedAt > :from)
            order by d.startedAt
            """)
    List<DowntimePeriod> findOverlapping(@Param("appId") Long appId,
                                         @Param("from") Instant from,
                                         @Param("to") Instant to);
}