package com.opspilot.security;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.core.annotation.Order;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.ProviderManager;
import org.springframework.security.authentication.dao.DaoAuthenticationProvider;
import org.springframework.security.config.annotation.authentication.configuration.AuthenticationConfiguration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.provisioning.InMemoryUserDetailsManager;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

import static org.springframework.security.config.Customizer.withDefaults;

@Configuration
@EnableWebSecurity
public class SecurityConfig {

    @Bean
    public JwtAuthenticationFilter jwtAuthenticationFilter() {
        return new JwtAuthenticationFilter();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

<<<<<<< HEAD
    // 1. AuthManager for your API (uses your CustomUserDetailsService)
    @Bean
=======
    // 1. Main AuthManager (for AuthController / API login) — marked @Primary
    @Bean
    @Primary
>>>>>>> fdcf82d (Mark main AuthenticationManager as @Primary to resolve ambiguity)
    public AuthenticationManager authenticationManager(AuthenticationConfiguration authConfig) throws Exception {
        return authConfig.getAuthenticationManager();
    }

    // 2. In-Memory User JUST for Actuator
    @Bean
    public UserDetailsService actuatorUserDetailsService(PasswordEncoder passwordEncoder) {
        UserDetails grafanaUser = User.builder()
                .username("grafana")
                .password(passwordEncoder.encode("2YK33gg>3H2m9hD<"))
                .roles("ACTUATOR")
                .build();
        return new InMemoryUserDetailsManager(grafanaUser);
    }

<<<<<<< HEAD
    // 3. AuthManager JUST for Actuator (Fixed for Spring Security 6)
    @Bean
    public AuthenticationManager actuatorAuthenticationManager(UserDetailsService actuatorUserDetailsService,
            PasswordEncoder passwordEncoder) {
        // FIX: Pass the UserDetailsService to the constructor
=======
    // 3. AuthManager JUST for Actuator
    @Bean
    public AuthenticationManager actuatorAuthenticationManager(UserDetailsService actuatorUserDetailsService, PasswordEncoder passwordEncoder) {
>>>>>>> fdcf82d (Mark main AuthenticationManager as @Primary to resolve ambiguity)
        DaoAuthenticationProvider provider = new DaoAuthenticationProvider(actuatorUserDetailsService);
        provider.setPasswordEncoder(passwordEncoder);
        return new ProviderManager(provider);
    }

    // 4. Actuator Chain (Runs First)
    @Bean
    @Order(1)
<<<<<<< HEAD
    public SecurityFilterChain actuatorFilterChain(HttpSecurity http,
            AuthenticationManager actuatorAuthenticationManager) throws Exception {
        http
                .securityMatcher("/actuator/**")
                .csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth.anyRequest().hasRole("ACTUATOR"))
                .httpBasic(withDefaults())
                .authenticationManager(actuatorAuthenticationManager);
=======
    public SecurityFilterChain actuatorFilterChain(HttpSecurity http, AuthenticationManager actuatorAuthenticationManager) throws Exception {
        http
            .securityMatcher("/actuator/**")
            .csrf(AbstractHttpConfigurer::disable)
            .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth.anyRequest().hasRole("ACTUATOR"))
            .httpBasic(withDefaults())
            .authenticationManager(actuatorAuthenticationManager);
>>>>>>> fdcf82d (Mark main AuthenticationManager as @Primary to resolve ambiguity)
        return http.build();
    }

    // 5. Main API Chain (Runs Second)
    @Bean
    @Order(2)
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http
<<<<<<< HEAD
                .csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/api/auth/**").permitAll()
                        .requestMatchers("/login", "/css/**", "/js/**").permitAll()
                        .requestMatchers("/api/**").authenticated()
                        .anyRequest().permitAll());
=======
            .csrf(AbstractHttpConfigurer::disable)
            .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/api/auth/**").permitAll()
                .requestMatchers("/login", "/css/**", "/js/**").permitAll()
                .requestMatchers("/api/**").authenticated()
                .anyRequest().permitAll());
>>>>>>> fdcf82d (Mark main AuthenticationManager as @Primary to resolve ambiguity)
        http.addFilterBefore(jwtAuthenticationFilter(), UsernamePasswordAuthenticationFilter.class);
        return http.build();
    }
}