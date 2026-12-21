-- Extend the lifecycle without rewriting or deleting existing relationships.
ALTER TABLE friendships
    DROP CHECK chk_friendship_status,
    ADD CONSTRAINT chk_friendship_status_v6
        CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED', 'CANCELED', 'REMOVED'));
