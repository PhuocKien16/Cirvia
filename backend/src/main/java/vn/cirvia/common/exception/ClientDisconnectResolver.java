package vn.cirvia.common.exception;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerExceptionResolver;
import org.springframework.web.servlet.HandlerMapping;
import org.springframework.web.servlet.ModelAndView;
import org.springframework.web.util.DisconnectedClientHelper;
import org.springframework.web.context.request.async.AsyncRequestNotUsableException;

/** Resolve only recognized disconnects before advice writes a second response. */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class ClientDisconnectResolver implements HandlerExceptionResolver {
    private static final Logger log = LoggerFactory.getLogger(ClientDisconnectResolver.class);

    @Override
    public ModelAndView resolveException(HttpServletRequest request, HttpServletResponse response,
            Object handler, Exception exception) {
        // Spring's helper also recognizes AsyncRequestNotUsableException by class name.
        // Require a recognized transport cause rather than suppressing every async failure.
        Throwable signal = exception;
        for (Throwable cursor = exception; cursor != null; cursor = cursor.getCause()) {
            if (cursor instanceof AsyncRequestNotUsableException) signal = cursor.getCause();
        }
        if (signal == null || !DisconnectedClientHelper.isClientDisconnectedException(signal)) return null;
        // Use the route template, without query strings, credentials or concrete media IDs.
        Object pattern = request.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE);
        log.debug("Client disconnected method={} route={}", request.getMethod(),
                pattern instanceof String route && route.length() <= 160 ? route : "unmapped");
        return new ModelAndView(); // Do not set status, flush or write to the closed stream.
    }
}
