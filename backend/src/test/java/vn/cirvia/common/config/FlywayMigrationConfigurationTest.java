package vn.cirvia.common.config;

import java.sql.Connection;
import java.sql.DatabaseMetaData;
import java.util.Arrays;
import javax.sql.DataSource;
import org.flywaydb.core.api.Location;
import org.flywaydb.core.api.configuration.FluentConfiguration;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class FlywayMigrationConfigurationTest {
    private DataSource database(String name, String version) throws Exception {
        var source = mock(DataSource.class);
        var connection = mock(Connection.class);
        var metadata = mock(DatabaseMetaData.class);
        when(source.getConnection()).thenReturn(connection);
        when(connection.getMetaData()).thenReturn(metadata);
        when(metadata.getDatabaseProductName()).thenReturn(name);
        when(metadata.getDatabaseProductVersion()).thenReturn(version);
        return source;
    }

    @Test
    void selectsMariaDbFromServerVersionEvenThroughMysqlDriver() throws Exception {
        var source = database("MySQL", "5.5.5-10.11.16-MariaDB");
        assertEquals("classpath:db/vendor/mariadb", FlywayMigrationConfiguration.vendorLocation(source));
        verify(source.getConnection()).close();
    }

    @Test
    void keepsOriginalMysqlMigrationForExistingMysqlInstallations() throws Exception {
        var configuration = new FluentConfiguration().dataSource(database("MySQL", "8.4.13"))
                .locations("classpath:db/migration");
        new FlywayMigrationConfiguration().friendshipMigrationDialect().customize(configuration);
        assertEquals(Arrays.asList("classpath:db/migration", "classpath:db/vendor/mysql"),
                Arrays.stream(configuration.getLocations()).map(Location::getDescriptor).toList());
    }

    @Test
    void leavesExplicitCustomLocationsAloneWithoutConnecting() throws Exception {
        var source = mock(DataSource.class);
        var configuration = new FluentConfiguration().dataSource(source).locations("filesystem:/custom/migrations");
        var original = configuration.getLocations().clone();
        new FlywayMigrationConfiguration().friendshipMigrationDialect().customize(configuration);
        assertArrayEquals(original, configuration.getLocations());
        verifyNoInteractions(source);
    }
}
