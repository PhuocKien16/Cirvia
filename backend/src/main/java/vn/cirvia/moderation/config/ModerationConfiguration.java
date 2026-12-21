package vn.cirvia.moderation.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.net.HttpURLConnection;
import java.time.Clock;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.web.client.RestClient;
import vn.cirvia.moderation.*;

@Configuration
@EnableConfigurationProperties(ModerationProperties.class)
public class ModerationConfiguration {
    @Bean
    public ModerationProvider moderationProvider(ModerationProperties properties, ObjectMapper mapper,
            @Value("${app.moderation.budget.per-minute:30}") int perMinute,
            @Value("${app.moderation.budget.per-hour:400}") int perHour) {
        var factory = new SimpleClientHttpRequestFactory() {
            @Override protected void prepareConnection(HttpURLConnection connection, String method) throws IOException {
                super.prepareConnection(connection, method);
                connection.setInstanceFollowRedirects(false);
            }
        };
        factory.setConnectTimeout(properties.connectTimeout()); factory.setReadTimeout(properties.readTimeout());
        return new BudgetedModerationProvider(new OpenAiModerationProvider(properties, RestClient.builder().requestFactory(factory).build(), mapper),
                Clock.systemUTC(),perMinute,perHour);
    }
    @Bean(name = "moderationExecutor")
    public ThreadPoolTaskExecutor moderationExecutor(ModerationProperties properties) {
        var executor = new ThreadPoolTaskExecutor();
        executor.setCorePoolSize(properties.workers()); executor.setMaxPoolSize(properties.workers());
        executor.setQueueCapacity(properties.queueCapacity()); executor.setThreadNamePrefix("cirvia-moderation-");
        executor.setAllowCoreThreadTimeOut(true); executor.setKeepAliveSeconds(30); executor.setDaemon(true);
        executor.setWaitForTasksToCompleteOnShutdown(false); executor.setAwaitTerminationSeconds(5);
        // Default AbortPolicy: saturation is recorded, never run provider I/O on the HTTP request thread.
        return executor;
    }
    @Bean
    public ModerationEngine moderationEngine(ModerationProperties properties, ModerationProvider provider,
            ModerationPolicy policy, @Qualifier("moderationExecutor") ThreadPoolTaskExecutor executor) {
        return new ModerationEngine(properties, provider, policy, executor, Clock.systemUTC());
    }
}
