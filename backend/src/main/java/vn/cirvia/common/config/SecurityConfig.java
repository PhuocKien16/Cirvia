package vn.cirvia.common.config;

import jakarta.servlet.http.HttpServletResponse;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.authentication.configuration.AuthenticationConfiguration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.security.web.authentication.Http403ForbiddenEntryPoint;
import vn.cirvia.common.security.JwtAuthenticationFilter;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    private final JwtAuthenticationFilter jwtAuthenticationFilter;

    public SecurityConfig(JwtAuthenticationFilter jwtAuthenticationFilter) {
        this.jwtAuthenticationFilter = jwtAuthenticationFilter;
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);
    }

    @Bean
    public AuthenticationManager authenticationManager(AuthenticationConfiguration authConfig) throws Exception {
        return authConfig.getAuthenticationManager();
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        var existingEntryPoint = new Http403ForbiddenEntryPoint();
        http
            .cors(Customizer.withDefaults())
            .csrf(AbstractHttpConfigurer::disable)
            .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            // Task 09 uses 401 for unauthenticated friend endpoints; existing API behavior is preserved.
            .exceptionHandling(exceptions -> exceptions.authenticationEntryPoint((request, response, failure) -> {
                String friendsPath = request.getContextPath() + "/api/v1/friends";
                String usersPath = request.getContextPath() + "/api/v1/users";
                String uri = request.getRequestURI();
                String postsPath = request.getContextPath() + "/api/v1/posts";
                boolean bookmarkPath = uri.equals(postsPath + "/saved")
                        || (uri.startsWith(postsPath + "/") && uri.substring(postsPath.length()).matches("/[^/]+/save"));
                boolean blockingPath = uri.equals(usersPath + "/me/blocked")
                        || (uri.startsWith(usersPath + "/") && uri.substring(usersPath.length()).matches("/[^/]+/block"));
                boolean passwordChangePath = uri.equals(request.getContextPath() + "/api/v1/auth/password/change");
                String chatPath = request.getContextPath() + "/api/v1/conversations";
                boolean chattingPath = uri.equals(chatPath) || uri.startsWith(chatPath + "/");
                String storiesPath = request.getContextPath() + "/api/v1/stories";
                boolean storyPath = uri.equals(storiesPath) || uri.startsWith(storiesPath + "/");
                if (uri.equals(friendsPath) || uri.startsWith(friendsPath + "/") || blockingPath || bookmarkPath || passwordChangePath || chattingPath || storyPath) {
                    // Write directly: sendError would dispatch to the authenticated /error route.
                    response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
                    if (storyPath) response.setHeader("Cache-Control","private, no-store");
                    response.setContentType("application/json");
                    response.setCharacterEncoding("UTF-8");
                    response.getWriter().write("{\"code\":\"UNAUTHORIZED\",\"message\":\"Vui lòng đăng nhập để sử dụng tính năng này.\"}");
                } else {
                    response.setHeader("X-Cirvia-Auth-Error", "SESSION_REQUIRED");
                    existingEntryPoint.commence(request, response, failure);
                }
            }))
            .authorizeHttpRequests(auth -> auth
                // OpenAPI / Swagger endpoints
                .requestMatchers("/v3/api-docs/**", "/swagger-ui/**", "/swagger-ui.html").permitAll()
                // Health endpoint - strictly allowed for anonymous probe
                .requestMatchers(HttpMethod.GET, "/api/v1/health").permitAll()
                // Upgrade only; no realtime data/actions before the bounded first-frame JWT authentication.
                .requestMatchers(HttpMethod.GET, "/ws/chat").permitAll()
                // Uploaded static media resources
                .requestMatchers(HttpMethod.GET, "/uploads/**").permitAll()
                .requestMatchers(HttpMethod.HEAD, "/uploads/**").permitAll()
                // Auth public endpoints
                .requestMatchers(HttpMethod.POST, "/api/v1/auth/register", "/api/v1/auth/login",
                        "/api/v1/auth/register/verify", "/api/v1/auth/register/resend-otp").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/v1/auth/password/forgot", "/api/v1/auth/password/forgot/resend",
                        "/api/v1/auth/password/forgot/verify", "/api/v1/auth/password/reset").permitAll()
                // Admin role enforcement
                .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                // Deny by default for any other requests unless authenticated
                .anyRequest().authenticated()
            );

        http.addFilterBefore(jwtAuthenticationFilter, UsernamePasswordAuthenticationFilter.class);

        return http.build();
    }
}

