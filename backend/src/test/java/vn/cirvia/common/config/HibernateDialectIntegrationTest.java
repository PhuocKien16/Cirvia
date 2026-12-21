package vn.cirvia.common.config;

import jakarta.persistence.EntityManagerFactory;
import java.util.Locale;
import javax.sql.DataSource;
import org.hibernate.dialect.*;
import org.hibernate.engine.spi.SessionFactoryImplementor;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.blocking.repository.UserBlockRepository;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
class HibernateDialectIntegrationTest {
    @Autowired DataSource dataSource;
    @Autowired EntityManagerFactory factory;
    @Autowired PlatformTransactionManager transactions;
    @Autowired UserBlockRepository blocks;

    @Test
    void dialectMatchesActualServerAndCurrentBlockReadUsesValidLockSyntax() throws Exception {
        try (var connection = dataSource.getConnection()) {
            var metadata = connection.getMetaData();
            String server = (metadata.getDatabaseProductName() + " "
                    + metadata.getDatabaseProductVersion()).toLowerCase(Locale.ROOT);
            var dialect = factory.unwrap(SessionFactoryImplementor.class).getJdbcServices().getDialect();
            if (server.contains("mariadb")) assertInstanceOf(MariaDBDialect.class, dialect);
            else if (server.contains("mysql")) assertEquals(MySQLDialect.class, dialect.getClass());
            else if (server.contains("h2")) assertInstanceOf(H2Dialect.class, dialect);
            else fail("Unexpected test database vendor");
        }
        // Exercise the exact locking query that failed when tapping Add Friend.
        assertDoesNotThrow(() -> new TransactionTemplate(transactions).execute(status ->
                blocks.currentBetween(Long.MAX_VALUE - 1, Long.MAX_VALUE)));
    }
}
