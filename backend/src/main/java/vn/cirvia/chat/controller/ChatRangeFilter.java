package vn.cirvia.chat.controller;

import jakarta.servlet.*;
import jakarta.servlet.http.*;
import java.io.IOException;
import java.util.*;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/** No entity validators are exposed in T27: If-Range cannot match, so serve the complete authorized file. */
@Component
public class ChatRangeFilter extends OncePerRequestFilter {
    @Override protected boolean shouldNotFilter(HttpServletRequest request) {
        String path=request.getRequestURI().substring(request.getContextPath().length());
        return !(path.startsWith("/api/v1/conversations/") || path.startsWith("/api/v1/stories/")) || !path.endsWith("/content") || request.getHeader("If-Range")==null
                || !(request.getMethod().equals("GET") || request.getMethod().equals("HEAD"));
    }
    @Override protected void doFilterInternal(HttpServletRequest request,HttpServletResponse response,FilterChain chain) throws ServletException,IOException {
        chain.doFilter(new HttpServletRequestWrapper(request) {
            @Override public String getHeader(String name) { return name.equalsIgnoreCase("Range")?null:super.getHeader(name); }
            @Override public Enumeration<String> getHeaders(String name) { return name.equalsIgnoreCase("Range")?Collections.emptyEnumeration():super.getHeaders(name); }
            @Override public Enumeration<String> getHeaderNames() {
                return Collections.enumeration(Collections.list(super.getHeaderNames()).stream().filter(h -> !h.equalsIgnoreCase("Range")).toList());
            }
        },response);
    }
}
