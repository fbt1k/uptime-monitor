package io.github.fbt1k.monitor.repo;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import io.github.fbt1k.monitor.model.AppUser;

public interface UserRepository extends JpaRepository<AppUser, Long> {
    Optional<AppUser> findByUsername(String username);
}