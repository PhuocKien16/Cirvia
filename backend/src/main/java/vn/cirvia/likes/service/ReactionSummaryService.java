package vn.cirvia.likes.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.likes.dto.ReactionSummaryDto;
import vn.cirvia.likes.repository.ReactionRepository;

/** Public batch read boundary; caller supplies its already authorized comment result set. */
@Service
public class ReactionSummaryService {
    private final ReactionRepository repository;
    public ReactionSummaryService(ReactionRepository repository) { this.repository=repository; }
    @Transactional(readOnly=true)
    public Map<Long,ReactionSummaryDto> comments(Collection<Long> ids,Long viewer) { return repository.summaries(true,ids,viewer); }
}
