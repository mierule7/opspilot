package com.opspilot.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.MutablePropertySources;

import java.net.URI;
import java.net.URISyntaxException;
import java.util.HashMap;
import java.util.Map;

public class RenderDatabaseEnvironmentPostProcessor implements EnvironmentPostProcessor {

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        String databaseUrl = environment.getProperty("DATABASE_URL");
        if (databaseUrl == null || databaseUrl.isBlank()) {
            return; // Not on Render — do nothing
        }

        try {
            URI uri = new URI(databaseUrl);
            String userInfo = uri.getUserInfo();
            if (userInfo == null || !userInfo.contains(":")) {
                return;
            }
            String[] creds = userInfo.split(":", 2);
            int port = uri.getPort() == -1 ? 5432 : uri.getPort();
            String jdbcUrl = "jdbc:postgresql://" + uri.getHost() + ":" + port + uri.getPath();

            Map<String, Object> props = new HashMap<>();
            props.put("spring.datasource.url", jdbcUrl);
            props.put("spring.datasource.username", creds[0]);
            props.put("spring.datasource.password", creds[1]);
            props.put("spring.datasource.driver-class-name", "org.postgresql.Driver");

            MutablePropertySources sources = environment.getPropertySources();
            sources.addFirst(new MapPropertySource("renderDatabase", props));

            System.out.println("RenderDatabaseEnvironmentPostProcessor: JDBC URL rewritten to " + jdbcUrl);
        } catch (URISyntaxException e) {
            System.err.println("Failed to parse DATABASE_URL: " + e.getMessage());
        }
    }
}