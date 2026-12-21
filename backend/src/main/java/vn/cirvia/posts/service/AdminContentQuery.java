package vn.cirvia.posts.service;

import java.util.Locale;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.posts.entity.PostVisibility;

/** Parameters shared by the two approved administrative content lists. */
public record AdminContentQuery(PageRequest page, String pattern, PostVisibility visibility) {
    public static AdminContentQuery of(String page, String size, String query, String visibility) {
        try {
            int number = Integer.parseInt(page), count = Integer.parseInt(size);
            if (number < 0 || count < 1 || count > 100) throw new IllegalArgumentException();
            String keyword = query == null ? "" : query.trim();
            if (keyword.length() > 120) throw new IllegalArgumentException();
            var state = visibility == null || visibility.isBlank() ? null : PostVisibility.valueOf(visibility);
            String pattern = "%" + keyword.toLowerCase(Locale.ROOT).replace("!", "!!")
                    .replace("%", "!%").replace("_", "!_") + "%";
            return new AdminContentQuery(PageRequest.of(number, count, Sort.by("createdAt", "id").descending()), pattern, state);
        } catch (IllegalArgumentException ex) {
            throw new BadRequestException("Trang phải từ 0; cỡ trang 1–100, từ khóa tối đa 120 ký tự và trạng thái hợp lệ.");
        }
    }
    public static long id(String value) {
        try {
            long id = Long.parseLong(value);
            if (id < 1) throw new IllegalArgumentException();
            return id;
        } catch (IllegalArgumentException ex) {
            throw new BadRequestException("Mã nội dung phải là số nguyên dương.");
        }
    }
}
