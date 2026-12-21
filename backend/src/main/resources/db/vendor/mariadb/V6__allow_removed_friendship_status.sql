-- MariaDB uses DROP CONSTRAINT for CHECK constraints.
ALTER TABLE friendships
    DROP CONSTRAINT chk_friendship_status,
    ADD CONSTRAINT chk_friendship_status_v6
        CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED', 'CANCELED', 'REMOVED'));
