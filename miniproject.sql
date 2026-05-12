CREATE DATABASE social_network;
USE social_network;
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_posts_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- FULLTEXT INDEX
CREATE FULLTEXT INDEX idx_posts_content
ON posts(content);
CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_comments_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    CONSTRAINT fk_comments_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);
CREATE TABLE likes (
    like_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_likes_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    CONSTRAINT fk_likes_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT uq_user_post UNIQUE(user_id, post_id)
);
CREATE TABLE friends (
    friend_ship_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_friends_user
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_friends_friend
    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);
CREATE TABLE post_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    post_content TEXT,
    deleted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users(username, password, email)
VALUES
('quan', '123456', 'quan@gmail.com'),
('an', '123456', 'an@gmail.com'),
('minh', '123456', 'minh@gmail.com');

INSERT INTO posts(user_id, content)
VALUES
(1, 'Xin chao moi nguoi'),
(2, 'Hom nay troi dep'),
(3, 'Hoc MySQL rat vui');

INSERT INTO likes(post_id, user_id)
VALUES
(1,2),
(1,3),
(2,1);

INSERT INTO comments(post_id, user_id, content)
VALUES
(1,2,'Bai viet hay'),
(1,3,'Dong y'),
(2,1,'Chuan');

INSERT INTO friends(user_id, friend_id)
VALUES
(1,2),
(2,3);
CREATE VIEW view_user_info AS
SELECT
    user_id,
    username,
    email,
    created_at
FROM users;
DELIMITER //

CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN

    IF EXISTS (
        SELECT 1
        FROM users
        WHERE username = p_username
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Username da ton tai';

    ELSEIF EXISTS (
        SELECT 1
        FROM users
        WHERE email = p_email
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email da ton tai';

    ELSE

        INSERT INTO users(username, password, email)
        VALUES(p_username, p_password, p_email);

    END IF;

END //

DELIMITER ;
DELIMITER //

CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;

END //

DELIMITER ;
DELIMITER //

CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count =
        CASE
            WHEN like_count > 0 THEN like_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

DELIMITER ;
DELIMITER //

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;

END //

DELIMITER ;
DELIMITER //

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0 THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

DELIMITER ;
DELIMITER //

CREATE PROCEDURE sp_user_activity_report()
BEGIN

    SELECT
        u.user_id,
        u.username,

        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.like_id) AS total_likes,
        COUNT(DISTINCT c.comment_id) AS total_comments

    FROM users u

    LEFT JOIN posts p
        ON u.user_id = p.user_id

    LEFT JOIN likes l
        ON u.user_id = l.user_id

    LEFT JOIN comments c
        ON u.user_id = c.user_id

    GROUP BY
        u.user_id,
        u.username;

END //

DELIMITER ;
DELIMITER //

CREATE PROCEDURE sp_delete_user(
    IN p_user_id INT
)
BEGIN

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;

    -- Xóa likes của user
    DELETE FROM likes
    WHERE user_id = p_user_id;

    -- Xóa likes thuộc bài viết của user
    DELETE FROM likes
    WHERE post_id IN (
        SELECT post_id
        FROM posts
        WHERE user_id = p_user_id
    );

    -- Xóa comments của user
    DELETE FROM comments
    WHERE user_id = p_user_id;

    -- Xóa comments thuộc bài viết của user
    DELETE FROM comments
    WHERE post_id IN (
        SELECT post_id
        FROM posts
        WHERE user_id = p_user_id
    );

    -- Xóa friends
    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    -- Xóa posts
    DELETE FROM posts
    WHERE user_id = p_user_id;

    -- Xóa user
    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;

END //

DELIMITER ;
DELIMITER //

CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN

    -- Không tự kết bạn
    IF NEW.user_id = NEW.friend_id THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Khong the ket ban voi chinh minh';

    END IF;

    -- Kiểm tra trùng
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.user_id
        AND friend_id = NEW.friend_id
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Da ton tai moi quan he ban be';

    END IF;

    -- Kiểm tra đảo chiều
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.friend_id
        AND friend_id = NEW.user_id
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Da ton tai loi moi ket ban nguoc chieu';

    END IF;

END //

DELIMITER ;

DELIMITER //

CREATE TRIGGER tg_after_post_delete
AFTER DELETE ON posts
FOR EACH ROW
BEGIN

    INSERT INTO post_logs(post_id, post_content)
    VALUES(OLD.post_id, OLD.content);

END //

DELIMITER ;
SELECT * FROM view_user_info;
-- Đăng ký user
CALL sp_add_user('long', '123456', 'long@gmail.com');

-- Thống kê
CALL sp_user_activity_report();

-- Xóa user
CALL sp_delete_user(1);

-- Test trigger kết bạn lỗi
INSERT INTO friends(user_id, friend_id)
VALUES(2,2);