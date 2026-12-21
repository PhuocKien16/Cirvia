package vn.cirvia.likes.repository;

import java.util.*;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;
import vn.cirvia.likes.ReactionType;
import vn.cirvia.likes.dto.ReactionSummaryDto;
import vn.cirvia.likes.dto.ReactorDto;

/** All identifiers are selected by server code. Values remain bound parameters. */
@Repository
public class ReactionRepository {
    private final NamedParameterJdbcTemplate jdbc;
    public ReactionRepository(NamedParameterJdbcTemplate jdbc) { this.jdbc=jdbc; }
    public ReactionType mine(boolean comment,long viewer,long target){String table=comment?"comment_reactions":"post_likes",column=comment?"comment_id":"post_id";return jdbc.queryForList("select reaction_type from "+table+" where user_id=:viewer and "+column+"=:target",Map.of("viewer",viewer,"target",target),String.class).stream().findFirst().map(ReactionType::valueOf).orElse(null);}
    public void set(boolean comment,long viewer,long target,ReactionType type) {
        String table=comment?"comment_reactions":"post_likes", column=comment?"comment_id":"post_id";
        jdbc.update("insert into "+table+" (user_id,"+column+",reaction_type,created_at) values (:viewer,:target,:type,CURRENT_TIMESTAMP) "
                +"on duplicate key update reaction_type=values(reaction_type)",Map.of("viewer",viewer,"target",target,"type",type.name()));
    }
    public void remove(boolean comment,long viewer,long target,boolean likeOnly) {
        String table=comment?"comment_reactions":"post_likes", column=comment?"comment_id":"post_id";
        jdbc.update("delete from "+table+" where user_id=:viewer and "+column+"=:target"+(likeOnly?" and reaction_type='LIKE'":""),
                Map.of("viewer",viewer,"target",target));
    }
    public Map<Long,ReactionSummaryDto> summaries(boolean comment,Collection<Long> targets,Long viewer) {
        if(targets.isEmpty())return Map.of();
        String table=comment?"comment_reactions":"post_likes", column=comment?"comment_id":"post_id";
        Map<Long,Map<ReactionType,Long>> counts=new HashMap<>();Map<Long,ReactionType> mine=new HashMap<>();
        var ids=targets.stream().distinct().toList();
        for(int from=0;from<ids.size();from+=250) {
            var batch=ids.subList(from,Math.min(from+250,ids.size()));
            jdbc.query("select "+column+" as target,reaction_type,count(*) as total,max(case when user_id=:viewer then 1 else 0 end) as mine "
                    +"from "+table+" where "+column+" in (:ids) group by "+column+",reaction_type",
                    Map.of("ids",batch,"viewer",viewer==null?-1L:viewer),rs -> {
                        long id=rs.getLong("target");var type=ReactionType.valueOf(rs.getString("reaction_type"));
                        counts.computeIfAbsent(id,k -> new EnumMap<>(ReactionType.class)).put(type,rs.getLong("total"));
                        if(rs.getInt("mine")==1)mine.put(id,type);
                    });
        }
        Map<Long,ReactionSummaryDto> result=new HashMap<>();
        for(long id:ids)result.put(id,ReactionSummaryDto.of(counts.getOrDefault(id,Map.of()),mine.get(id)));
        return result;
    }

    // Fixed server-selected tables/columns; all caller values remain bound.
    // Public user projection and visibility predicates are applied before paging.
    private String visibleReactors(boolean comment) {
        String table = comment ? "comment_reactions" : "post_likes";
        String target = comment ? "comment_id" : "post_id";
        return " from " + table + " r join users u on u.id=r.user_id "
                + "where r." + target + "=:target and u.status='ACTIVE' "
                + "and not exists (select 1 from user_blocks b where "
                + "(b.blocker_id=:viewer and b.blocked_id=u.id) "
                + "or (b.blocked_id=:viewer and b.blocker_id=u.id)) ";
    }

    public Map<ReactionType, Long> visibleCounts(boolean comment, long viewer, long target) {
        Map<ReactionType, Long> counts = new EnumMap<>(ReactionType.class);
        jdbc.query("select r.reaction_type,count(*) as total" + visibleReactors(comment)
                + "group by r.reaction_type", Map.of("viewer", viewer, "target", target),
                rs -> { counts.put(ReactionType.valueOf(rs.getString("reaction_type")), rs.getLong("total")); });
        return counts;
    }

    public List<ReactorDto> reactors(boolean comment, long viewer, long target,
                                     ReactionType type, long offset, int size) {
        Map<String, Object> parameters = new HashMap<>(Map.of(
                "viewer", viewer, "target", target, "offset", offset, "size", size));
        if (type != null) parameters.put("type", type.name());
        return jdbc.query("select u.id,u.display_name,u.avatar_id,r.reaction_type"
                + visibleReactors(comment) + (type == null ? "" : "and r.reaction_type=:type ")
                + "order by u.id asc limit :size offset :offset", parameters,
                (rs, row) -> new ReactorDto(rs.getLong("id"), rs.getString("display_name"),
                        rs.getString("avatar_id"), ReactionType.valueOf(rs.getString("reaction_type"))));
    }
}
