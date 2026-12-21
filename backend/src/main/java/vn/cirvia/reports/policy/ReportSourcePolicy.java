package vn.cirvia.reports.policy;

import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportTargetType;

/** Source availability for an already-authorized report projection; never grants read permission. */
public final class ReportSourcePolicy {
    private ReportSourcePolicy() {}
    public static String availableText(Report report) {
        if(report.getTargetType()==ReportTargetType.POST) {
            var post=report.getPost();return available(post)?post.getText():null;
        }
        if(report.getTargetType()==ReportTargetType.COMMENT) {
            var comment=report.getComment();
            return comment!=null&&comment.getVisibility()!=PostVisibility.DELETED&&comment.getDeletedAt()==null
                    &&available(comment.getPost())?comment.getText():null;
        }
        return null;
    }
    private static boolean available(Post post){return post!=null&&post.getVisibility()!=null&&post.getVisibility()!=PostVisibility.DELETED&&post.getDeletedAt()==null;}
}
