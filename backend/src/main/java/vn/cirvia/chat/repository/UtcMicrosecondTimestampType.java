package vn.cirvia.chat.repository;

import java.sql.*;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import org.hibernate.type.descriptor.*;
import org.hibernate.type.descriptor.java.JavaType;
import org.hibernate.type.descriptor.jdbc.*;

/**
 * Chat-only TIMESTAMP(6) binding. Connector/J identifies local MariaDB's compatibility prefix as MySQL
 * 5.5 and truncates fractional seconds in setTimestamp, even for server-prepared statements.
 * Bind the same UTC wall time as a fixed SQL timestamp string only for that compatibility case.
 * Other servers keep the standard binder, including H2's timestamp-with-zone semantics.
 * This changes neither the shared driver nor other modules' mappings.
 */
public class UtcMicrosecondTimestampType extends TimestampUtcAsJdbcTimestampJdbcType {
    private static final DateTimeFormatter FORMAT=DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm:ss.SSSSSS").withZone(ZoneOffset.UTC);
    @Override public <X> ValueBinder<X> getBinder(JavaType<X> javaType) {
        ValueBinder<X> standard=super.getBinder(javaType);
        ValueBinder<X> withZone=TimestampUtcAsOffsetDateTimeJdbcType.INSTANCE.getBinder(javaType);
        return new BasicBinder<>(javaType,this) {
            @Override protected void doBind(PreparedStatement statement,X value,int index,WrapperOptions options) throws SQLException {
                if (compatibilityBinding(statement.getConnection())) statement.setString(index,FORMAT.format(javaType.unwrap(value,Instant.class,options)));
                else if (statement.getConnection().getMetaData().getDatabaseProductName().equals("H2")) withZone.bind(statement,value,index,options);
                else standard.bind(statement,value,index,options);
            }
            @Override protected void doBind(CallableStatement statement,X value,String name,WrapperOptions options) throws SQLException {
                if (compatibilityBinding(statement.getConnection())) statement.setString(name,FORMAT.format(javaType.unwrap(value,Instant.class,options)));
                else if (statement.getConnection().getMetaData().getDatabaseProductName().equals("H2")) withZone.bind(statement,value,name,options);
                else standard.bind(statement,value,name,options);
            }
        };
    }
    private static boolean compatibilityBinding(Connection connection) throws SQLException {
        var metadata=connection.getMetaData();
        return metadata.getDatabaseMajorVersion()==5 && metadata.getDatabaseMinorVersion()==5
                && metadata.getDatabaseProductVersion().toLowerCase(java.util.Locale.ROOT).contains("mariadb");
    }
}

