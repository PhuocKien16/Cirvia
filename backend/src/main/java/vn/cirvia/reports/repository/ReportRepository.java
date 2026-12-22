package vn.cirvia.reports.repository;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;

import java.util.List;

@Repository
public interface ReportRepository extends JpaRepository<Report, Long> {

    interface StateCount {
        ReportState getState();
        long getTotal();
    }

    interface TargetTypeCount {
        ReportTargetType getTargetType();
        long getTotal();
    }

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from Report r where r.id=:id")
    java.util.Optional<Report> lockForReview(@Param("id") Long id);

    boolean existsByReporterIdAndPostIdAndState(Long reporterId, Long postId, ReportState state);

    boolean existsByReporterIdAndCommentIdAndState(Long reporterId, Long commentId, ReportState state);

    Page<Report> findByStateOrderByCreatedAtDesc(ReportState state, Pageable pageable);

    Page<Report> findAllByOrderByCreatedAtDesc(Pageable pageable);

    Page<Report> findByReporterIdOrderByCreatedAtDesc(Long reporterId, Pageable pageable);

    @Query("select r.state as state, count(r) as total from Report r group by r.state")
    List<StateCount> countByStateGrouped();

    @Query("select r.targetType as targetType, count(r) as total from Report r group by r.targetType")
    List<TargetTypeCount> countByTargetTypeGrouped();

    @Query(value = """
            select r from Report r
            join fetch r.reporter rep
            left join fetch r.post rp
            left join fetch rp.author rpa
            left join fetch r.comment rc
            left join fetch rc.author rca
            left join fetch rc.post rcp
            where (:state is null or r.state = :state)
              and (:targetType is null or r.targetType = :targetType)
              and (:reason is null or r.reason = :reason)
              and (:pattern is null
                   or str(r.id) like :pattern escape '!'
                   or (rp is not null and str(rp.id) like :pattern escape '!')
                   or (rc is not null and str(rc.id) like :pattern escape '!')
                   or lower(rep.displayName) like :pattern escape '!'
                   or (rpa is not null and lower(rpa.displayName) like :pattern escape '!')
                   or (rca is not null and lower(rca.displayName) like :pattern escape '!')
                   or (r.detail is not null and lower(r.detail) like :pattern escape '!')
                   or (rp.visibility <> vn.cirvia.posts.entity.PostVisibility.DELETED and rp.deletedAt is null
                       and lower(rp.text) like :pattern escape '!')
                   or (rc.visibility <> vn.cirvia.posts.entity.PostVisibility.DELETED and rc.deletedAt is null
                       and rcp.visibility <> vn.cirvia.posts.entity.PostVisibility.DELETED and rcp.deletedAt is null
                       and lower(rc.text) like :pattern escape '!'))
            """,
            countQuery = """
            select count(r) from Report r
            join r.reporter rep
            left join r.post rp
            left join rp.author rpa
            left join r.comment rc
            left join rc.author rca
            left join rc.post rcp
            where (:state is null or r.state = :state)
              and (:targetType is null or r.targetType = :targetType)
              and (:reason is null or r.reason = :reason)
              and (:pattern is null
                   or str(r.id) like :pattern escape '!'
                   or (rp is not null and str(rp.id) like :pattern escape '!')
                   or (rc is not null and str(rc.id) like :pattern escape '!')
                   or lower(rep.displayName) like :pattern escape '!'
                   or (rpa is not null and lower(rpa.displayName) like :pattern escape '!')
                   or (rca is not null and lower(rca.displayName) like :pattern escape '!')
                   or (r.detail is not null and lower(r.detail) like :pattern escape '!')
                   or (rp.visibility <> vn.cirvia.posts.entity.PostVisibility.DELETED and rp.deletedAt is null
                       and lower(rp.text) like :pattern escape '!')
                   or (rc.visibility <> vn.cirvia.posts.entity.PostVisibility.DELETED and rc.deletedAt is null
                       and rcp.visibility <> vn.cirvia.posts.entity.PostVisibility.DELETED and rcp.deletedAt is null
                       and lower(rc.text) like :pattern escape '!'))
            """)
    Page<Report> adminSearch(
            @Param("state") ReportState state,
            @Param("targetType") ReportTargetType targetType,
            @Param("reason") ReportReason reason,
            @Param("pattern") String pattern,
            Pageable pageable);
}

