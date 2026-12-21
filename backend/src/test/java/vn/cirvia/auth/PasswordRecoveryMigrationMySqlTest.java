package vn.cirvia.auth;

import java.sql.*;
import java.util.Locale;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named="TASK1718_MYSQL_URL", matches=".+")
class PasswordRecoveryMigrationMySqlTest {
    @Test void v11PreservesAllExistingUserAndSessionData() throws Exception {
        String url=System.getenv("TASK1718_MYSQL_URL");
        assertTrue(url.matches("jdbc:mysql://127\\.0\\.0\\.1:(3306|3308)/cirvia_task1718_[A-Za-z0-9_]+(?:\\?.*)?"),"An isolated Task 17–18 schema is required");
        String username=System.getenv().getOrDefault("TASK1718_MYSQL_USER","root");
        String password=System.getenv().getOrDefault("TASK1718_MYSQL_PASSWORD","");
        String vendor;
        try(Connection c=DriverManager.getConnection(url,username,password)) {
            var meta=c.getMetaData(); vendor=(meta.getDatabaseProductName()+meta.getDatabaseProductVersion()).toLowerCase(Locale.ROOT).contains("mariadb")?"mariadb":"mysql";
        }
        String[] locations={"classpath:db/migration","classpath:db/vendor/"+vendor};
        Flyway.configure().dataSource(url,username,password).locations(locations).target("10").load().migrate();
        String email="legacy-"+UUID.randomUUID()+"@cirvia.test";
        String hash=new BCryptPasswordEncoder(12).encode("Legacy-fixture-password!");
        String sessionId=UUID.randomUUID().toString(); long userId;
        try(Connection c=DriverManager.getConnection(url,username,password)) {
            try(PreparedStatement s=c.prepareStatement("insert into users(email,password_hash,display_name,role,status,created_at,updated_at) values(?,?,?,'ADMIN','ACTIVE',CURRENT_TIMESTAMP(6),CURRENT_TIMESTAMP(6))",Statement.RETURN_GENERATED_KEYS)) {
                s.setString(1,email);s.setString(2,hash);s.setString(3,"Legacy fixture");s.executeUpdate();try(ResultSet r=s.getGeneratedKeys()){r.next();userId=r.getLong(1);}
            }
            try(PreparedStatement s=c.prepareStatement("insert into user_sessions(id,user_id,token_hash,expires_at,created_at) values(?,?,?,TIMESTAMPADD(DAY,1,CURRENT_TIMESTAMP(6)),CURRENT_TIMESTAMP(6))")) {
                s.setString(1,sessionId);s.setLong(2,userId);s.setString(3,"b".repeat(64));s.executeUpdate();
            }
        }
        assertEquals(1,Flyway.configure().dataSource(url,username,password).locations(locations).load().migrate().migrationsExecuted);
        try(Connection c=DriverManager.getConnection(url,username,password)) {
            try(PreparedStatement s=c.prepareStatement("select password_hash,role,status from users where id=?")) {
                s.setLong(1,userId);try(ResultSet r=s.executeQuery()){assertTrue(r.next());assertEquals(hash,r.getString(1));assertEquals("ADMIN",r.getString(2));assertEquals("ACTIVE",r.getString(3));}
            }
            try(PreparedStatement s=c.prepareStatement("select token_hash,revoked_at from user_sessions where id=?")) {
                s.setString(1,sessionId);try(ResultSet r=s.executeQuery()){assertTrue(r.next());assertEquals("b".repeat(64),r.getString(1));assertNull(r.getObject(2));}
            }
            try(ResultSet r=c.createStatement().executeQuery("select count(*) from flyway_schema_history where success=true")){r.next();assertEquals(11,r.getInt(1));}
            try(ResultSet r=c.createStatement().executeQuery("select count(*) from password_reset_requests")){r.next();assertEquals(0,r.getInt(1));}
        }
    }
}
