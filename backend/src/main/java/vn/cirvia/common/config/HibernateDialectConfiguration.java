package vn.cirvia.common.config;

import java.sql.SQLException;
import java.util.Locale;
import javax.sql.DataSource;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.dialect.MariaDBDialect;
import org.springframework.boot.autoconfigure.orm.jpa.HibernatePropertiesCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
public class HibernateDialectConfiguration {
    @Bean
    HibernatePropertiesCustomizer serverHibernateDialect(DataSource dataSource) {
        return properties -> {
            var explicitDialect = properties.get(AvailableSettings.DIALECT);
            if (explicitDialect != null && !explicitDialect.toString().isBlank()) return;
            // Let Hibernate detect ordinary MySQL/H2. Connector/J can identify a MariaDB
            // server as MySQL, so inspect the server version as well as the product name.
            try (var connection = dataSource.getConnection()) {
                var metadata = connection.getMetaData();
                String server = (metadata.getDatabaseProductName() + " "
                        + metadata.getDatabaseProductVersion()).toLowerCase(Locale.ROOT);
                if (server.contains("mariadb")) {
                    properties.put(AvailableSettings.DIALECT, MariaDBDialect.class.getName());
                } else {
                    properties.remove(AvailableSettings.DIALECT);
                }
            } catch (SQLException exception) {
                throw new IllegalStateException("Cannot detect database vendor for Hibernate", exception);
            }
        };
    }
}
