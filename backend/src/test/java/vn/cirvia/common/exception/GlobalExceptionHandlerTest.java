package vn.cirvia.common.exception;

import org.junit.jupiter.api.Test;
import org.springframework.dao.InvalidDataAccessResourceUsageException;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.*;
import static org.hamcrest.Matchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class GlobalExceptionHandlerTest {
    @RestController
    static class FailingController {
        @GetMapping("/test/internal-failure")
        String fail() {
            throw new InvalidDataAccessResourceUsageException(
                    "JDBC exception executing SQL [select * from user_blocks for share]",
                    new java.sql.SQLSyntaxErrorException("MariaDB syntax error at share"));
        }
    }

    @Test
    void internalDatabaseFailureDoesNotExposeSqlOrExceptionDetailsInHttpResponse() throws Exception {
        var mvc = MockMvcBuilders.standaloneSetup(new FailingController())
                .setControllerAdvice(new GlobalExceptionHandler()).build();
        mvc.perform(get("/test/internal-failure"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.code").value("INTERNAL_SERVER_ERROR"))
                .andExpect(jsonPath("$.message").value("Hệ thống đang gặp sự cố. Vui lòng thử lại sau."))
                .andExpect(content().string(not(containsString("user_blocks"))))
                .andExpect(content().string(not(containsString("JDBC"))))
                .andExpect(content().string(not(containsString("MariaDB"))));
    }
}
