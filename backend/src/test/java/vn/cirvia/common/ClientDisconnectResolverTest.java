package vn.cirvia.common;

import java.io.IOException;
import org.apache.catalina.connector.ClientAbortException;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.web.context.request.async.AsyncRequestNotUsableException;
import vn.cirvia.common.exception.ClientDisconnectResolver;
import static org.junit.jupiter.api.Assertions.*;

class ClientDisconnectResolverTest {
    final ClientDisconnectResolver resolver = new ClientDisconnectResolver();

    @Test void abortedByteArrayTransferDoesNotBreakTheNextResponse() throws Exception {
        var converter = new org.springframework.http.converter.ByteArrayHttpMessageConverter();
        var cancelled = new org.springframework.mock.http.MockHttpOutputMessage() {
            @Override public java.io.OutputStream getBody() {
                return new java.io.OutputStream() {
                    @Override public void write(int value) throws IOException {
                        throw new ClientAbortException(new IOException("Connection reset by peer"));
                    }
                };
            }
        };
        byte[] bytes = new byte[16384];
        var abort = assertThrows(ClientAbortException.class, () ->
                converter.write(bytes, org.springframework.http.MediaType.APPLICATION_OCTET_STREAM, cancelled));
        assertNotNull(resolver.resolveException(new MockHttpServletRequest(),
                new MockHttpServletResponse(), null, abort));
        var next = new org.springframework.mock.http.MockHttpOutputMessage();
        converter.write(bytes, org.springframework.http.MediaType.APPLICATION_OCTET_STREAM, next);
        assertArrayEquals(bytes, next.getBodyAsBytes());
        assertEquals(bytes.length, next.getHeaders().getContentLength());
    }

    @Test void recognizedAbortIsHandledWithoutWritingOrChangingCommittedResponse() throws Exception {
        var request = new MockHttpServletRequest("GET", "/api/v1/stories/1/content");
        var response = new MockHttpServletResponse();
        response.setStatus(206);
        response.getOutputStream().write(new byte[]{1, 2, 3});
        response.flushBuffer();
        var error = new AsyncRequestNotUsableException("ServletOutputStream failed to write",
                new ClientAbortException(new IOException("An established connection was aborted")));
        assertNotNull(resolver.resolveException(request, response, null, error));
        assertEquals(206, response.getStatus());
        assertArrayEquals(new byte[]{1, 2, 3}, response.getContentAsByteArray());
    }

    @Test void genericIoAndUnrecognizedAsyncFailuresRemainUnhandled() {
        var request = new MockHttpServletRequest();
        var response = new MockHttpServletResponse();
        for (var error : new Exception[]{new IOException("Disk read failed"),
                new AsyncRequestNotUsableException("Response unusable", new IOException("Storage unavailable")),
                new IllegalStateException("Unexpected application defect")}) {
            assertNull(resolver.resolveException(request, response, null, error));
        }
    }
}
