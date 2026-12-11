package io.github.fbt1k.monitor.security;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import io.github.fbt1k.monitor.model.AppUser;
import io.github.fbt1k.monitor.model.Role;
import io.github.fbt1k.monitor.repo.UserRepository;

/** Создаёт учётные записи admin и user при первом запуске (пароли из конфигурации, в БД - только хэш). */
@Component
public class DataInitializer implements ApplicationRunner {

    private final UserRepository users;
    private final PasswordEncoder encoder;
    private final String adminPassword;
    private final String userPassword;

    public DataInitializer(UserRepository users, PasswordEncoder encoder,
                           @Value("${monitor.admin-password}") String adminPassword,
                           @Value("${monitor.user-password}") String userPassword) {
        this.users = users;
        this.encoder = encoder;
        this.adminPassword = adminPassword;
        this.userPassword = userPassword;
    }

    @Override
    public void run(ApplicationArguments args) {
        createIfAbsent("admin", adminPassword, Role.ADMIN);
        createIfAbsent("user", userPassword, Role.USER);
    }

    private void createIfAbsent(String username, String rawPassword, Role role) {
        if (users.findByUsername(username).isEmpty()) {
            users.save(new AppUser(username, encoder.encode(rawPassword), role));
        }
    }
}

