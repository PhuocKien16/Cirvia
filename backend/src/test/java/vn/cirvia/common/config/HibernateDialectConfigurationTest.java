package vn.cirvia.common.config;

import java.sql.*;
import java.util.HashMap;
import javax.sql.DataSource;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.dialect.MariaDBDialect;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class HibernateDialectConfigurationTest {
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
    void detectsMariaDbEvenWhenMysqlConnectorReportsMysql() throws Exception {
        var source = database("MySQL", "5.5.5-10.11.16-MariaDB");
        var properties = new HashMap<String, Object>();
        new HibernateDialectConfiguration().serverHibernateDialect(source).customize(properties);
        assertEquals(MariaDBDialect.class.getName(), properties.get(AvailableSettings.DIALECT));
        verify(source.getConnection()).close();
    }

    @Test
    void permitsNormalMysqlDetectionAndPreservesOtherSettings() throws Exception {
        var source = database("MySQL", "8.4.13");
        var properties = new HashMap<String, Object>();
        properties.put(AvailableSettings.DIALECT, "");
        properties.put("hibernate.format_sql", true);
        new HibernateDialectConfiguration().serverHibernateDialect(source).customize(properties);
        assertFalse(properties.containsKey(AvailableSettings.DIALECT));
        assertEquals(true, properties.get("hibernate.format_sql"));
        verify(source.getConnection()).close();
    }

    @Test
    void honorsExplicitDialectWithoutOpeningAnotherConnection() {
        var source = mock(DataSource.class);
        var properties = new HashMap<String, Object>();
        properties.put(AvailableSettings.DIALECT, "org.hibernate.dialect.H2Dialect");
        new HibernateDialectConfiguration().serverHibernateDialect(source).customize(properties);
        assertEquals("org.hibernate.dialect.H2Dialect", properties.get(AvailableSettings.DIALECT));
        verifyNoInteractions(source);
    }

    @Test
    void failsClearlyInsteadOfSilentlyChoosingTheWrongDialect() throws Exception {
        var source = mock(DataSource.class);
        when(source.getConnection()).thenThrow(new SQLException("offline"));
        assertThrows(IllegalStateException.class, () -> new HibernateDialectConfiguration()
                .serverHibernateDialect(source).customize(new HashMap<>()));
    }
}
