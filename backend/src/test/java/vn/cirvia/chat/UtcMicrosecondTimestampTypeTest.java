package vn.cirvia.chat;

import java.sql.*;
import java.time.*;
import java.util.*;
import org.hibernate.type.descriptor.WrapperOptions;
import org.hibernate.type.descriptor.java.InstantJavaType;
import org.junit.jupiter.api.Test;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class UtcMicrosecondTimestampTypeTest {
    @Test void offsetSessionAndMicrosecondsSurviveActualBindAndExtraction()throws Exception {
        try(var connection=DriverManager.getConnection("jdbc:h2:mem:timestamp-"+UUID.randomUUID(),"sa","");var sql=connection.createStatement()) {
            sql.execute("set time zone '+07:00'");sql.execute("create table time_probe(at timestamp(6) with time zone)");
            var type=new UtcMicrosecondTimestampType();var options=mock(WrapperOptions.class);
            when(options.getJdbcTimeZone()).thenReturn(TimeZone.getTimeZone("UTC"));
            Instant expected=Instant.parse("2026-01-01T01:02:03.123456Z");
            try(var insert=connection.prepareStatement("insert into time_probe values(?)")) {
                type.getBinder(InstantJavaType.INSTANCE).bind(insert,expected,1,options);insert.executeUpdate();
            }
            try(var rows=sql.executeQuery("select at from time_probe")) {
                assertTrue(rows.next());assertEquals(expected,type.getExtractor(InstantJavaType.INSTANCE).extract(rows,1,options));
                assertEquals(expected,rows.getObject(1,OffsetDateTime.class).toInstant());
            }
        }
    }
}
