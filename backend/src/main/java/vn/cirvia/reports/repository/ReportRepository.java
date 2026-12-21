package vn.cirvia.reports.repository;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportState;

@Repository
public interface ReportRepository extends JpaRepository<Report, Long> {

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @org.springframework.data.jpa.repository.Query("select r from Report r where r.id=:id")
    java.util.Optional<Report> lockForReview(@org.springframework.data.repository.query.Param("id") Long id);

    boolean existsByReporterIdAndPostIdAndState(Long reporterId, Long postId, ReportState state);

    boolean existsByReporterIdAndCommentIdAndState(Long reporterId, Long commentId, ReportState state);

    Page<Report> findByStateOrderByCreatedAtDesc(ReportState state, Pageable pageable);

    Page<Report> findAllByOrderByCreatedAtDesc(Pageable pageable);

    Page<Report> findByReporterIdOrderByCreatedAtDesc(Long reporterId, Pageable pageable);
}

