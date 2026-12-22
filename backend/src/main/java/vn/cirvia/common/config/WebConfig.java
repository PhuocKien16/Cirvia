package vn.cirvia.common.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.util.Arrays;
import java.util.List;

@Configuration
public class WebConfig implements WebMvcConfigurer {

    @Value("${app.cors.allowed-origins:http://localhost:5173}")
    private String allowedOrigins;
    // /uploads is served by MediaReadController, after reference visibility checks.

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration configuration = new CorsConfiguration();
        List<String> origins = Arrays.asList(allowedOrigins.split(","));
        configuration.setAllowedOrigins(origins);
        configuration.setAllowedMethods(Arrays.asList("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        configuration.setAllowedHeaders(Arrays.asList("Authorization", "Content-Type", "X-Requested-With", "Accept", "Origin"));
        configuration.setExposedHeaders(Arrays.asList("Authorization", "X-Cirvia-Auth-Error", "Content-Disposition"));
        configuration.setAllowCredentials(true);
        configuration.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        // Private Chat media only. Preserve the existing origins and all legacy endpoint CORS policies.
        CorsConfiguration chat = new CorsConfiguration(configuration);
        chat.setAllowedMethods(Arrays.asList("GET", "HEAD", "POST", "PUT", "PATCH", "OPTIONS"));
        chat.setAllowedHeaders(Arrays.asList("Authorization", "Content-Type", "X-Requested-With", "Accept", "Origin",
                "Range", "If-Range", "Content-Length", "X-Content-SHA256"));
        chat.setExposedHeaders(Arrays.asList("Accept-Ranges", "Content-Range", "Content-Length", "Content-Disposition"));
        source.registerCorsConfiguration("/api/v1/conversations/**", chat);
        CorsConfiguration media = new CorsConfiguration(configuration);
        media.setAllowedMethods(Arrays.asList("GET", "HEAD", "OPTIONS"));
        media.setAllowedHeaders(Arrays.asList("Authorization", "Accept", "Origin", "Range", "If-Range", "If-None-Match", "If-Modified-Since"));
        media.setExposedHeaders(Arrays.asList("Accept-Ranges", "Content-Range", "Content-Length"));
        source.registerCorsConfiguration("/uploads/**", media);
        source.registerCorsConfiguration("/**", configuration);
        return source;
    }
}
