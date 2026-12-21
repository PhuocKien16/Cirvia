package vn.cirvia.common.config;

import java.sql.SQLException;
import java.util.Arrays;
import java.util.Locale;
import java.util.stream.Stream;
import javax.sql.DataSource;
import org.flywaydb.core.api.Location;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.autoconfigure.flyway.FlywayConfigurationCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
@ConditionalOnProperty(prefix = "spring.flyway", name = "enabled", havingValue = "true", matchIfMissing = true)
public class FlywayMigrationConfiguration {
    @Bean
    FlywayConfigurationCustomizer friendshipMigrationDialect() {
        return configuration -> {
            var locations = configuration.getLocations();
            if (Arrays.stream(locations).noneMatch(location ->
                    location.getDescriptor().equals("classpath:db/migration"))) {
                return;
            }
            String vendorLocation = vendorLocation(configuration.getDataSource());
            configuration.locations(Stream.concat(Arrays.stream(locations).map(Location::getDescriptor),
                    Stream.of(vendorLocation)).distinct().toArray(String[]::new));
        };
    }

    static String vendorLocation(DataSource dataSource) {
        try (var connection = dataSource.getConnection()) {
            var metadata = connection.getMetaData();
            // Connector/J may report product "MySQL" for a MariaDB server.
            String product = (metadata.getDatabaseProductName() + " "
                    + metadata.getDatabaseProductVersion()).toLowerCase(Locale.ROOT);
            if (product.contains("mariadb")) {
                return "classpath:db/vendor/mariadb";
            }
            if (product.contains("mysql")) {
                return "classpath:db/vendor/mysql";
            }
            throw new IllegalStateException("Flyway migrations require MySQL or local MariaDB");
        } catch (SQLException exception) {
            throw new IllegalStateException("Cannot detect database vendor for Flyway migrations", exception);
        }
    }
}
