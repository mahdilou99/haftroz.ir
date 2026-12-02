<?php
session_start();
require_once 'config.php';

if (isset($_POST['login'])) {
    if ($_POST['password'] === $admin_pass) {
        $_SESSION['admin_logged_in'] = true;
    } else {
        $error = "رمز عبور اشتباه است. لطفاً دوباره تلاش کنید.";
    }
}
if (isset($_GET['logout'])) { session_destroy(); header("Location: admin.php"); exit; }

if (!isset($_SESSION['admin_logged_in'])) {
?>
<!DOCTYPE html>
<html lang="fa" dir="rtl">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>ورود به پنل مدیریت هفت روز</title>
    <link href="https://cdn.jsdelivr.net/gh/rastikerdar/vazirmatn@v33.003/Vazirmatn-font-face.css" rel="stylesheet" type="text/css" />
    <style>
        *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Vazirmatn', system-ui, sans-serif;
            background: radial-gradient(circle at top, #1b2238 0%, #0a0d16 65%);
            color: #f8fafc;
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
        }
        .login-card {
            width: 100%;
            max-width: 420px;
            background: #131826;
            border: 1px solid #242d45;
            border-radius: 24px;
            padding: 40px 32px;
            box-shadow: 0 24px 60px rgba(0, 0, 0, 0.45);
            text-align: center;
        }
        .login-icon {
            width: 64px;
            height: 64px;
            border-radius: 18px;
            background: rgba(245, 158, 11, 0.14);
            border: 1px solid rgba(245, 158, 11, 0.35);
            color: #f59e0b;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            margin-bottom: 20px;
        }
        h1 { font-size: 1.5rem; font-weight: 800; margin-bottom: 8px; color: #f8fafc; }
        p.sub { color: #94a3b8; font-size: 0.92rem; margin-bottom: 28px; }
        input[type="password"] {
            width: 100%;
            padding: 14px 16px;
            border-radius: 12px;
            border: 1px solid #2b3654;
            background: #0b0f1a;
            color: #f8fafc;
            font-family: inherit;
            font-size: 1rem;
            margin-bottom: 16px;
            transition: border-color 0.2s, box-shadow 0.2s;
        }
        input[type="password"]:focus {
            outline: none;
            border-color: #f59e0b;
            box-shadow: 0 0 0 3px rgba(245, 158, 11, 0.2);
        }
        button {
            width: 100%;
            padding: 14px 20px;
            border-radius: 12px;
            border: none;
            background: linear-gradient(135deg, #f59e0b, #ea580c);
            color: #0b0f1a;
            font-family: inherit;
            font-size: 1rem;
            font-weight: 800;
            cursor: pointer;
            transition: transform 0.18s ease, box-shadow 0.18s ease;
        }
        button:hover { transform: translateY(-2px); box-shadow: 0 10px 24px rgba(245, 158, 11, 0.28); }
        button:focus-visible { outline: 2px solid #ffffff; outline-offset: 2px; }
        .err {
            margin-top: 16px;
            padding: 12px;
            border-radius: 10px;
            background: rgba(239, 68, 68, 0.14);
            border: 1px solid rgba(239, 68, 68, 0.35);
            color: #fca5a5;
            font-size: 0.9rem;
        }
    </style>
</head>
<body>
    <div class="login-card">
        <div class="login-icon" aria-hidden="true">
            <svg width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2 3h6a4 4 0 0 1 4 4v14a3 3 0 0 0-3-3H2z"/><path d="M22 3h-6a4 4 0 0 0-4 4v14a3 3 0 0 1 3-3h7z"/></svg>
        </div>
        <h1>پنل مدیریت هفت روز</h1>
        <p class="sub">برای دسترسی به مدیریت قصه‌ها، صداها و آمار وارد شوید</p>
        <form method="POST">
            <input type="password" name="password" placeholder="رمز عبور مدیریت" required autofocus>
            <button type="submit" name="login">ورود به پنل مدیریت</button>
        </form>
        <?php if(isset($error)) echo "<div class='err'>" . htmlspecialchars($error) . "</div>"; ?>
    </div>
</body>
</html>
<?php exit; }

try {
    $pdo = new PDO("mysql:host=$db_host;dbname=$db_name;charset=utf8mb4", $db_user, $db_pass);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

    $pdo->exec("CREATE TABLE IF NOT EXISTS `settings` (
        `setting_key` VARCHAR(100) PRIMARY KEY,
        `setting_value` TEXT NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    $pdo->exec("CREATE TABLE IF NOT EXISTS `app_installs` (
        `id` INT AUTO_INCREMENT PRIMARY KEY,
        `device_id` VARCHAR(100) NOT NULL UNIQUE,
        `app_version` VARCHAR(50) DEFAULT '1.0.0',
        `ip_address` VARCHAR(50) DEFAULT NULL,
        `open_count` INT DEFAULT 1,
        `first_seen` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        `last_seen` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        INDEX (`device_id`),
        INDEX (`last_seen`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    $pdo->exec("CREATE TABLE IF NOT EXISTS `app_events` (
        `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
        `device_id` VARCHAR(100) NOT NULL,
        `event_type` VARCHAR(50) NOT NULL,
        `event_label` VARCHAR(255) DEFAULT NULL,
        `ip_address` VARCHAR(50) DEFAULT NULL,
        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX (`device_id`),
        INDEX (`event_type`),
        INDEX (`created_at`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    // 1. تنظیمات و تبلیغات
    if (isset($_POST['save_ad'])) {
        $ad_code = $_POST['ad_code'] ?? '';
        $ad_title = $_POST['ad_title'] ?? '';
        $ad_target_url = $_POST['ad_target_url'] ?? '';
        $ad_active = isset($_POST['ad_active']) ? '1' : '0';

        $banner_image = null;
        if (isset($_FILES['banner_file']) && $_FILES['banner_file']['error'] === UPLOAD_ERR_OK) {
            $ext = strtolower(pathinfo($_FILES['banner_file']['name'], PATHINFO_EXTENSION));
            if (in_array($ext, ['jpg', 'jpeg', 'png', 'webp', 'gif'])) {
                $bName = 'ad_' . time() . '.' . $ext;
                $dest = __DIR__ . '/uploads/ads/' . $bName;
                if (!is_dir(__DIR__ . '/uploads/ads')) mkdir(__DIR__ . '/uploads/ads', 0775, true);
                if (move_uploaded_file($_FILES['banner_file']['tmp_name'], $dest)) {
                    $banner_image = 'uploads/ads/' . $bName;
                }
            }
        } elseif (!empty($_POST['ad_banner_image_url'])) {
            $banner_image = trim($_POST['ad_banner_image_url']);
        }

        $stmt = $pdo->prepare("INSERT INTO settings (setting_key, setting_value) VALUES (?, ?) ON DUPLICATE KEY UPDATE setting_value = ?");
        $stmt->execute(['ad_code', $ad_code, $ad_code]);
        $stmt->execute(['ad_title', $ad_title, $ad_title]);
        $stmt->execute(['ad_target_url', $ad_target_url, $ad_target_url]);
        $stmt->execute(['ad_active', $ad_active, $ad_active]);
        if ($banner_image !== null) {
            $stmt->execute(['ad_banner_image', $banner_image, $banner_image]);
        }
        $msg = "تنظیمات تبلیغات با موفقیت ذخیره شد.";
    }

    // 2. عملیات صداها
    function sendUserEmail($email, $name, $status) {
        if (empty($email)) return;
        $name = $name ?: 'کاربر';
        $subject = ($status === 'approved') ? "تایید قصه شما در سایت هفت روز" : "رد قصه شما در سایت هفت روز";
        if ($status === 'approved') {
            $message = "سلام $name عزیز،\n\nتبریک! فایل صوتی شما توسط ادمین تایید شد و هم‌اکنون در سایت هفت روز قرار گرفت.\nاز مشارکت شما در دنیای قصه‌ها سپاسگزاریم.\n\nتیم پشتیبانی هفت روز";
        } else {
            $message = "سلام $name عزیز،\n\nفایل صوتی ارسالی شما با توجه به شاخصه‌های اصلی سایت مورد تایید مدیریت قرار نگرفت و متاسفانه رد شد.\nلطفاً بخش راهنمای ارسال صدا را با دقت بخوانید و با توجه به راهنمای سایت اقدام به ارسال صدای خود کنید.\n\nتیم پشتیبانی هفت روز";
        }
        $headers = "From: noreply@haftroz.ir\r\nContent-Type: text/plain; charset=utf-8";
        @mail($email, $subject, $message, $headers);
    }

    if (isset($_GET['del_rec'])) {
        $id = (int)$_GET['del_rec'];
        $stmt = $pdo->prepare("SELECT r.file_path, u.name, u.email FROM recordings r LEFT JOIN users u ON r.user_id = u.id WHERE r.id = ?");
        $stmt->execute([$id]);
        $info = $stmt->fetch(PDO::FETCH_ASSOC);

        if ($info) {
            $filePath = __DIR__ . '/' . ltrim($info['file_path'], '/');
            if (file_exists($filePath) && is_file($filePath)) @unlink($filePath);
            sendUserEmail($info['email'], $info['name'], 'rejected');
        }

        $stmt = $pdo->prepare("DELETE FROM recordings WHERE id = ?"); $stmt->execute([$id]);
        header("Location: admin.php?tab=recordings&msg=deleted"); exit;
    }

    if (isset($_GET['approve_rec'])) {
        $id = (int)$_GET['approve_rec'];
        $stmt = $pdo->prepare("SELECT u.name, u.email FROM recordings r LEFT JOIN users u ON r.user_id = u.id WHERE r.id = ?");
        $stmt->execute([$id]);
        $info = $stmt->fetch(PDO::FETCH_ASSOC);

        $stmt = $pdo->prepare("UPDATE recordings SET is_approved = 1 WHERE id = ?"); $stmt->execute([$id]);
        if ($info) sendUserEmail($info['email'], $info['name'], 'approved');
        header("Location: admin.php?tab=recordings&msg=approved"); exit;
    }

    if (isset($_GET['reject_rec'])) {
        $stmt = $pdo->prepare("UPDATE recordings SET is_approved = 0 WHERE id = ?"); $stmt->execute([(int)$_GET['reject_rec']]);
        header("Location: admin.php?tab=recordings&msg=rejected"); exit;
    }

    // 3. عملیات داستان‌ها
    try { $pdo->exec("ALTER TABLE stories ADD COLUMN image_url VARCHAR(255) NULL"); } catch(Exception $e) {}

    if (isset($_POST['add_story'])) {
        $title = $_POST['title'];
        $content = $_POST['content_text'];
        $order = (int)$_POST['order_index'];
        $image_url = null;
        if (isset($_FILES['image']) && $_FILES['image']['error'] === UPLOAD_ERR_OK) {
            $ext = strtolower(pathinfo($_FILES['image']['name'], PATHINFO_EXTENSION));
            if (in_array($ext, ['jpg', 'jpeg', 'png', 'webp'])) {
                $imgName = time() . '_' . rand(100, 999) . '.' . $ext;
                $dest = __DIR__ . '/uploads/stories/' . $imgName;
                if (!is_dir(__DIR__ . '/uploads/stories')) mkdir(__DIR__ . '/uploads/stories', 0775, true);
                if (move_uploaded_file($_FILES['image']['tmp_name'], $dest)) $image_url = 'uploads/stories/' . $imgName;
            }
        }
        $stmt = $pdo->prepare("INSERT INTO stories (category_name, title, content_text, order_index, image_url) VALUES ('c1', ?, ?, ?, ?)");
        $stmt->execute([$title, $content, $order, $image_url]);
        header("Location: admin.php?tab=stories&msg=added"); exit;
    }

    if (isset($_POST['edit_story'])) {
        $id = (int)$_POST['story_id'];
        $title = $_POST['title'];
        $content = $_POST['content_text'];
        $order = (int)$_POST['order_index'];
        $image_url = null;
        if (isset($_FILES['image']) && $_FILES['image']['error'] === UPLOAD_ERR_OK) {
            $ext = strtolower(pathinfo($_FILES['image']['name'], PATHINFO_EXTENSION));
            if (in_array($ext, ['jpg', 'jpeg', 'png', 'webp'])) {
                $imgName = time() . '_' . rand(100, 999) . '.' . $ext;
                $dest = __DIR__ . '/uploads/stories/' . $imgName;
                if (!is_dir(__DIR__ . '/uploads/stories')) mkdir(__DIR__ . '/uploads/stories', 0775, true);
                if (move_uploaded_file($_FILES['image']['tmp_name'], $dest)) $image_url = 'uploads/stories/' . $imgName;
            }
        }
        if ($image_url) {
            $stmt = $pdo->prepare("UPDATE stories SET title = ?, content_text = ?, order_index = ?, image_url = ? WHERE id = ?");
            $stmt->execute([$title, $content, $order, $image_url, $id]);
        } else {
            $stmt = $pdo->prepare("UPDATE stories SET title = ?, content_text = ?, order_index = ? WHERE id = ?");
            $stmt->execute([$title, $content, $order, $id]);
        }
        header("Location: admin.php?tab=stories&msg=edited"); exit;
    }

    if (isset($_GET['del_story'])) {
        $id = (int)$_GET['del_story'];
        $stmt = $pdo->prepare("DELETE FROM stories WHERE id = ?");
        $stmt->execute([$id]);
        header("Location: admin.php?tab=stories&msg=deleted"); exit;
    }

    $pdo->exec("CREATE TABLE IF NOT EXISTS `recording_votes` (
        `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
        `recording_id` INT NOT NULL,
        `voter_hash` VARCHAR(64) NOT NULL,
        `rating` TINYINT NOT NULL DEFAULT 5,
        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        UNIQUE KEY `uniq_vote` (`recording_id`, `voter_hash`),
        INDEX (`recording_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    // خواندن داده‌ها
    $recordings = $pdo->query("
        SELECT r.*, u.name as user_name, s.title as story_title,
               COALESCE(v.votes_count, 0) as votes_count,
               COALESCE(v.avg_rating, 0) as avg_rating
        FROM recordings r
        LEFT JOIN users u ON r.user_id = u.id
        LEFT JOIN stories s ON r.story_id = s.id
        LEFT JOIN (
            SELECT recording_id, COUNT(*) as votes_count, ROUND(AVG(rating), 1) as avg_rating
            FROM recording_votes GROUP BY recording_id
        ) v ON r.id = v.recording_id
        ORDER BY r.id DESC LIMIT 100
    ")->fetchAll(PDO::FETCH_ASSOC);

    $settingsStmt = $pdo->query("SELECT setting_key, setting_value FROM settings");
    $settings = $settingsStmt->fetchAll(PDO::FETCH_KEY_PAIR);
    $current_ad = $settings['ad_code'] ?? '';
    $ad_title = $settings['ad_title'] ?? '';
    $ad_banner_image = $settings['ad_banner_image'] ?? '';
    $ad_target_url = $settings['ad_target_url'] ?? '';
    $ad_active = isset($settings['ad_active']) ? ($settings['ad_active'] === '1') : false;

    $totalStoriesCount = (int)$pdo->query("SELECT COUNT(*) FROM stories")->fetchColumn();
    try {
        $stories = $pdo->query("SELECT id, title, content_text, order_index, image_url FROM stories ORDER BY order_index ASC, id DESC LIMIT 900")->fetchAll(PDO::FETCH_ASSOC);
    } catch (Exception $e) {
        $stories = $pdo->query("SELECT id, title, content_text, image_url FROM stories ORDER BY id DESC LIMIT 900")->fetchAll(PDO::FETCH_ASSOC);
    }

    $statInstalls = (int)$pdo->query("SELECT COUNT(*) FROM app_installs")->fetchColumn();
    $statOpens = (int)$pdo->query("SELECT COALESCE(SUM(open_count), 0) FROM app_installs")->fetchColumn();
    $statToday = (int)$pdo->query("SELECT COUNT(*) FROM app_installs WHERE DATE(last_seen) = CURDATE()")->fetchColumn();
    $statAdClicks = (int)$pdo->query("SELECT COUNT(*) FROM app_events WHERE event_type = 'ad_click'")->fetchColumn();
    $statRecordStarts = (int)$pdo->query("SELECT COUNT(*) FROM app_events WHERE event_type = 'record_start'")->fetchColumn();
    $statShares = (int)$pdo->query("SELECT COUNT(*) FROM app_events WHERE event_type = 'share_click'")->fetchColumn();

    $topStories = $pdo->query("SELECT event_label, COUNT(*) as views FROM app_events WHERE event_type = 'story_view' AND event_label != '' GROUP BY event_label ORDER BY views DESC LIMIT 10")->fetchAll(PDO::FETCH_ASSOC);
    $recentEvents = $pdo->query("SELECT * FROM app_events ORDER BY id DESC LIMIT 25")->fetchAll(PDO::FETCH_ASSOC);

} catch (Exception $e) { die("DB Error: " . htmlspecialchars($e->getMessage())); }

$activeTab = $_GET['tab'] ?? 'analytics';
?>
<!DOCTYPE html>
<html lang="fa" dir="rtl">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>پنل مدیریت هفت روز</title>
    <link href="https://cdn.jsdelivr.net/gh/rastikerdar/vazirmatn@v33.003/Vazirmatn-font-face.css" rel="stylesheet" type="text/css" />
    <style>
        :root {
            --bg: #0a0d16;
            --surface: #131826;
            --surface-2: #1a2135;
            --border: #242e47;
            --text: #f8fafc;
            --muted: #94a3b8;
            --accent: #f59e0b;
            --accent-strong: #ea580c;
            --green: #10b981;
            --red: #ef4444;
            --blue: #3b82f6;
        }
        *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Vazirmatn', system-ui, sans-serif;
            background: var(--bg);
            color: var(--text);
            line-height: 1.75;
            min-height: 100vh;
        }
        .wrap { max-width: 1280px; margin: 0 auto; padding: 24px 20px 60px; }

        /* هدر */
        .header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 16px;
            flex-wrap: wrap;
            background: var(--surface);
            border: 1px solid var(--border);
            border-radius: 18px;
            padding: 18px 24px;
            margin-bottom: 24px;
        }
        .brand { display: flex; align-items: center; gap: 12px; }
        .brand-icon {
            width: 44px; height: 44px; border-radius: 12px;
            background: rgba(245, 158, 11, 0.14);
            border: 1px solid rgba(245, 158, 11, 0.35);
            color: var(--accent);
            display: flex; align-items: center; justify-content: center;
        }
        .brand h1 { font-size: 1.25rem; font-weight: 800; color: var(--text); }
        .brand small { display: block; font-size: 0.82rem; color: var(--muted); }
        .header-actions { display: flex; align-items: center; gap: 10px; }

        /* پیام اطلاع‌رسانی */
        .alert {
            display: flex; align-items: center; gap: 10px;
            padding: 14px 18px; border-radius: 12px;
            margin-bottom: 20px; font-weight: 600; font-size: 0.94rem;
            background: rgba(16, 185, 129, 0.14);
            border: 1px solid rgba(16, 185, 129, 0.35);
            color: #6ee7b7;
        }

        /* تب‌ها */
        .tabs {
            display: flex; gap: 10px; margin-bottom: 20px; flex-wrap: wrap;
        }
        .tab-btn {
            display: inline-flex; align-items: center; gap: 8px;
            background: var(--surface);
            color: var(--muted);
            border: 1px solid var(--border);
            padding: 11px 20px;
            cursor: pointer;
            border-radius: 12px;
            font-weight: 700;
            font-family: inherit;
            font-size: 0.92rem;
            transition: background 0.2s, color 0.2s, border-color 0.2s;
        }
        .tab-btn:hover { background: var(--surface-2); color: var(--text); }
        .tab-btn.active {
            background: linear-gradient(135deg, var(--accent), var(--accent-strong));
            color: #0b0f1a;
            border-color: transparent;
        }
        .tab-btn:focus-visible, .btn:focus-visible { outline: 2px solid #fff; outline-offset: 2px; }

        .tab-content {
            display: none;
            background: var(--surface);
            padding: 28px;
            border-radius: 18px;
            border: 1px solid var(--border);
        }
        .tab-content.active { display: block; }
        .section-head {
            display: flex; justify-content: space-between; align-items: center;
            gap: 16px; flex-wrap: wrap; margin-bottom: 18px;
        }
        .section-head h2 { font-size: 1.25rem; font-weight: 800; color: var(--accent); }
        .subtext { color: var(--muted); font-size: 0.92rem; margin-bottom: 22px; }

        /* کارت‌های آماری */
        .stat-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
            gap: 16px;
            margin-bottom: 28px;
        }
        .stat-card {
            background: var(--surface-2);
            border: 1px solid var(--border);
            border-radius: 14px;
            padding: 20px;
            transition: border-color 0.2s, transform 0.2s;
        }
        .stat-card:hover { border-color: rgba(245, 158, 11, 0.45); transform: translateY(-2px); }
        .stat-card.primary { border-color: rgba(245, 158, 11, 0.55); }
        .stat-top { display: flex; justify-content: space-between; align-items: center; color: var(--muted); font-size: 0.85rem; margin-bottom: 10px; }
        .stat-val { font-size: 1.9rem; font-weight: 800; color: var(--accent); line-height: 1.2; }

        .two-col { display: grid; grid-template-columns: repeat(auto-fit, minmax(340px, 1fr)); gap: 22px; }
        h3.subhead { font-size: 1.05rem; font-weight: 700; color: var(--text); margin-bottom: 12px; display: flex; align-items: center; gap: 8px; }

        /* جدول‌ها */
        .table-wrap { overflow-x: auto; border-radius: 12px; border: 1px solid var(--border); }
        table { width: 100%; border-collapse: collapse; background: var(--surface-2); font-size: 0.9rem; }
        th, td { border-bottom: 1px solid var(--border); padding: 12px 14px; text-align: center; vertical-align: middle; }
        th { background: #0e1320; color: var(--accent); font-weight: 700; white-space: nowrap; }
        tr:last-child td { border-bottom: none; }
        tbody tr:hover { background: rgba(255, 255, 255, 0.025); }
        .td-right { text-align: right; }

        .badge {
            display: inline-block; padding: 4px 10px; border-radius: 999px;
            font-size: 0.78rem; font-weight: 700;
        }
        .badge-ok { background: rgba(16, 185, 129, 0.15); color: #6ee7b7; border: 1px solid rgba(16, 185, 129, 0.35); }
        .badge-wait { background: rgba(245, 158, 11, 0.15); color: #fcd34d; border: 1px solid rgba(245, 158, 11, 0.35); }
        .badge-tag { background: #0e1320; color: #cbd5e1; border: 1px solid var(--border); }

        /* دکمه‌ها */
        .btn {
            display: inline-flex; align-items: center; justify-content: center; gap: 6px;
            padding: 8px 14px; color: #fff; text-decoration: none; border-radius: 10px;
            border: none; cursor: pointer; font-family: inherit; font-size: 0.85rem; font-weight: 700;
            transition: opacity 0.18s, transform 0.18s;
            margin: 2px;
        }
        .btn:hover { opacity: 0.92; transform: translateY(-1px); }
        .btn-gold { background: linear-gradient(135deg, var(--accent), var(--accent-strong)); color: #0b0f1a; }
        .btn-green { background: #059669; }
        .btn-orange { background: #d97706; }
        .btn-blue { background: #2563eb; }
        .btn-red { background: #dc2626; }
        .btn-ghost { background: var(--surface-2); color: var(--text); border: 1px solid var(--border); }

        /* فرم‌ها */
        .form-card {
            max-width: 720px; background: var(--surface-2);
            padding: 24px; border-radius: 16px; border: 1px solid var(--border);
        }
        label { display: block; margin-top: 16px; margin-bottom: 6px; color: #e2e8f0; font-weight: 700; font-size: 0.9rem; }
        input[type="text"], input[type="url"], input[type="number"], input[type="file"], input[type="search"], textarea, select {
            width: 100%; padding: 12px 14px;
            background: #0b0f1a; color: var(--text);
            border: 1px solid var(--border); border-radius: 10px;
            font-family: 'Vazirmatn', system-ui, sans-serif; font-size: 0.94rem;
            transition: border-color 0.2s, box-shadow 0.2s;
        }
        input:focus, textarea:focus { outline: none; border-color: var(--accent); box-shadow: 0 0 0 3px rgba(245, 158, 11, 0.18); }
        .check-row {
            display: flex; align-items: center; gap: 10px; cursor: pointer;
            margin-top: 0; padding: 12px 14px; background: #0b0f1a;
            border: 1px solid var(--border); border-radius: 10px;
        }
        .check-row input { width: 20px; height: 20px; accent-color: var(--accent); cursor: pointer; }
        .search-bar { max-width: 380px; margin-bottom: 16px; }

        /* مودال */
        .modal {
            display: none; position: fixed; inset: 0;
            background: rgba(5, 8, 16, 0.82); backdrop-filter: blur(6px);
            z-index: 100; overflow-y: auto; padding: 20px;
        }
        .modal-content {
            background: var(--surface); margin: 3% auto; padding: 28px;
            width: 100%; max-width: 720px; border-radius: 18px;
            border: 1px solid rgba(245, 158, 11, 0.45);
            box-shadow: 0 24px 60px rgba(0, 0, 0, 0.55);
        }
        .modal-head { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; }
        .modal-head h2 { color: var(--accent); font-size: 1.2rem; }
        .modal-actions { display: flex; justify-content: flex-end; gap: 10px; margin-top: 20px; }

        @media (max-width: 768px) {
            .wrap { padding: 14px 12px 40px; }
            .tab-content { padding: 18px 14px; }
            .two-col { grid-template-columns: 1fr; }
        }
    </style>
</head>
<body>
<div class="wrap">
    <header class="header">
        <div class="brand">
            <div class="brand-icon" aria-hidden="true">
                <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2 3h6a4 4 0 0 1 4 4v14a3 3 0 0 0-3-3H2z"/><path d="M22 3h-6a4 4 0 0 0-4 4v14a3 3 0 0 1 3-3h7z"/></svg>
            </div>
            <div>
                <h1>پنل مدیریت اپلیکیشن هفت روز</h1>
                <small>مجموع داستان‌ها: <?php echo number_format($totalStoriesCount); ?> قصه | میزبانی آلمان</small>
            </div>
        </div>
        <div class="header-actions">
            <a href="/" target="_blank" class="btn btn-ghost">مشاهده سایت</a>
            <a href="?logout=1" class="btn btn-red">خروج از پنل</a>
        </div>
    </header>

    <?php if(isset($msg)): ?>
        <div class="alert"><?php echo htmlspecialchars($msg); ?></div>
    <?php endif; ?>
    <?php if(isset($_GET['msg'])): ?>
        <div class="alert">عملیات با موفقیت ثبت و ذخیره شد.</div>
    <?php endif; ?>

    <!-- تب‌ها -->
    <nav class="tabs" role="tablist">
        <button class="tab-btn <?php echo $activeTab == 'analytics' ? 'active' : ''; ?>" onclick="openTab('analytics', this)">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 3v18h18"/><path d="m19 9-5 5-4-4-3 3"/></svg>
            آمار و تحلیل کاربران
        </button>
        <button class="tab-btn <?php echo $activeTab == 'recordings' ? 'active' : ''; ?>" onclick="openTab('recordings', this)">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3Z"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/><line x1="12" x2="12" y1="19" y2="22"/></svg>
            صداهای ارسالی کاربران
        </button>
        <button class="tab-btn <?php echo $activeTab == 'stories' ? 'active' : ''; ?>" onclick="openTab('stories', this)">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 19.5v-15A2.5 2.5 0 0 1 6.5 2H20v20H6.5a2.5 2.5 0 0 1 0-5H20"/></svg>
            مدیریت داستان‌ها (<?php echo number_format($totalStoriesCount); ?>)
        </button>
        <button class="tab-btn <?php echo $activeTab == 'settings' ? 'active' : ''; ?>" onclick="openTab('settings', this)">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect width="20" height="14" x="2" y="5" rx="2"/><line x1="2" x2="22" y1="10" y2="10"/></svg>
            تنظیمات و تبلیغات
        </button>
    </nav>

    <!-- تب ۱: آمار -->
    <section id="analytics" class="tab-content <?php echo $activeTab == 'analytics' ? 'active' : ''; ?>">
        <div class="section-head">
            <h2>آمار و رهگیری زنده اپلیکیشن</h2>
        </div>
        <p class="subtext">این آمار مستقیماً از کاربران اپلیکیشن بدون نیاز به سرویس جانبی ثبت می‌شود.</p>

        <div class="stat-grid">
            <div class="stat-card primary">
                <div class="stat-top"><span>نصب‌های یکتا (کاربران کل)</span></div>
                <div class="stat-val"><?php echo number_format($statInstalls); ?></div>
            </div>
            <div class="stat-card">
                <div class="stat-top"><span>کل دفعات باز شدن اپ</span></div>
                <div class="stat-val" style="color:#38bdf8;"><?php echo number_format($statOpens); ?></div>
            </div>
            <div class="stat-card">
                <div class="stat-top"><span>کاربران فعال امروز</span></div>
                <div class="stat-val" style="color:#34d399;"><?php echo number_format($statToday); ?></div>
            </div>
            <div class="stat-card">
                <div class="stat-top"><span>شروع ضبط صدا</span></div>
                <div class="stat-val" style="color:#fb923c;"><?php echo number_format($statRecordStarts); ?></div>
            </div>
            <div class="stat-card">
                <div class="stat-top"><span>کلیک روی تبلیغات</span></div>
                <div class="stat-val" style="color:#fbbf24;"><?php echo number_format($statAdClicks); ?></div>
            </div>
            <div class="stat-card">
                <div class="stat-top"><span>اشتراک‌گذاری برنامه</span></div>
                <div class="stat-val" style="color:#2dd4bf;"><?php echo number_format($statShares); ?></div>
            </div>
        </div>

        <div class="two-col">
            <div>
                <h3 class="subhead">۱۰ داستان پرخواننده‌تر</h3>
                <div class="table-wrap">
                    <table>
                        <thead><tr><th width="48">#</th><th class="td-right">عنوان داستان</th><th width="90">بازدید</th></tr></thead>
                        <tbody>
                        <?php if(empty($topStories)): ?>
                            <tr><td colspan="3" style="color:var(--muted);">هنوز آماری ثبت نشده است.</td></tr>
                        <?php else: foreach($topStories as $idx => $ts): ?>
                            <tr>
                                <td><?php echo $idx + 1; ?></td>
                                <td class="td-right"><?php echo htmlspecialchars($ts['event_label']); ?></td>
                                <td><strong style="color:var(--accent);"><?php echo number_format($ts['views']); ?></strong></td>
                            </tr>
                        <?php endforeach; endif; ?>
                        </tbody>
                    </table>
                </div>
            </div>

            <div>
                <h3 class="subhead">آخرین تعاملات زنده</h3>
                <div class="table-wrap">
                    <table>
                        <thead><tr><th>دستگاه</th><th>رویداد</th><th class="td-right">جزئیات</th><th>زمان</th></tr></thead>
                        <tbody>
                        <?php if(empty($recentEvents)): ?>
                            <tr><td colspan="4" style="color:var(--muted);">هیچ فعالیتی ثبت نشده است.</td></tr>
                        <?php else: foreach($recentEvents as $re): ?>
                            <tr>
                                <td dir="ltr" style="font-size:0.78rem; color:var(--muted);"><?php echo htmlspecialchars(substr($re['device_id'], 0, 10)); ?>…</td>
                                <td><span class="badge badge-tag"><?php echo htmlspecialchars($re['event_type']); ?></span></td>
                                <td class="td-right" style="font-size:0.84rem;"><?php echo htmlspecialchars($re['event_label']); ?></td>
                                <td dir="ltr" style="font-size:0.78rem; color:var(--muted); white-space:nowrap;"><?php echo htmlspecialchars($re['created_at']); ?></td>
                            </tr>
                        <?php endforeach; endif; ?>
                        </tbody>
                    </table>
                </div>
            </div>
        </div>
    </section>

    <!-- تب ۲: صداها -->
    <section id="recordings" class="tab-content <?php echo $activeTab == 'recordings' ? 'active' : ''; ?>">
        <div class="section-head">
            <h2>صداهای ضبط‌شده توسط کاربران</h2>
        </div>
        <p class="subtext">تا زمانی که دکمه «تایید انتشار» را نزنید، هیچ صدایی در صفحه اصلی سایت نمایش داده نمی‌شود.</p>
        <div class="table-wrap">
            <table>
                <thead><tr><th>شناسه</th><th class="td-right">نام داستان</th><th>گوینده</th><th>امتیاز مردم</th><th>وضعیت</th><th>تاریخ</th><th>پخش و عملیات</th></tr></thead>
                <tbody>
                <?php if(empty($recordings)): ?>
                    <tr><td colspan="7" style="color:var(--muted);">هنوز صدایی ثبت نشده است.</td></tr>
                <?php else: foreach($recordings as $r): ?>
                    <tr>
                        <td><?php echo (int)$r['id']; ?></td>
                        <td class="td-right"><strong style="color:var(--accent);"><?php echo htmlspecialchars($r['story_title'] ?? ('قصه #' . $r['story_id'])); ?></strong></td>
                        <td><?php echo htmlspecialchars($r['user_name'] ?? 'کاربر مهمان'); ?></td>
                        <td>
                            <?php if((int)($r['votes_count'] ?? 0) > 0): ?>
                                <span class="badge badge-wait"><?php echo number_format((float)$r['avg_rating'], 1); ?> از ۵ (<?php echo (int)$r['votes_count']; ?> رای)</span>
                            <?php else: ?>
                                <span style="color:var(--muted); font-size:0.82rem;">بدون رای</span>
                            <?php endif; ?>
                        </td>
                        <td>
                            <?php if($r['is_approved']): ?>
                                <span class="badge badge-ok">تایید و منتشر شده</span>
                            <?php else: ?>
                                <span class="badge badge-wait">در انتظار بررسی</span>
                            <?php endif; ?>
                        </td>
                        <td dir="ltr" style="font-size:0.82rem; color:var(--muted);"><?php echo htmlspecialchars($r['created_at']); ?></td>
                        <td>
                            <audio controls preload="none" src="/api/<?php echo htmlspecialchars($r['file_path']); ?>" style="height:34px; width:210px; margin-bottom:8px;"></audio><br>
                            <?php if($r['is_approved']): ?>
                                <a href="?reject_rec=<?php echo (int)$r['id']; ?>" class="btn btn-orange">لغو انتشار</a>
                            <?php else: ?>
                                <a href="?approve_rec=<?php echo (int)$r['id']; ?>" class="btn btn-green">تایید انتشار</a>
                            <?php endif; ?>
                            <a href="?del_rec=<?php echo (int)$r['id']; ?>" class="btn btn-red" onclick="return confirm('از حذف کامل این فایل صوتی مطمئن هستید؟')">حذف</a>
                        </td>
                    </tr>
                <?php endforeach; endif; ?>
                </tbody>
            </table>
        </div>
    </section>

    <!-- تب ۳: داستان‌ها -->
    <section id="stories" class="tab-content <?php echo $activeTab == 'stories' ? 'active' : ''; ?>">
        <div class="section-head">
            <h2>لیست داستان‌های اپلیکیشن</h2>
            <button class="btn btn-gold" style="padding:10px 18px;" onclick="openModal('addStoryModal')">+ افزودن داستان جدید</button>
        </div>
        <p class="subtext">عدد کمتر در ستون «ترتیب» یعنی داستان بالاتر در ابتدای اپلیکیشن نمایش داده می‌شود (رتبه ۱ تا ۱۰۰ اختصاص به گزیده سعدی، کلیله و دمنه و نظامی دارد).</p>

        <div class="search-bar">
            <input type="search" id="storySearch" placeholder="جست‌وجوی سریع در عنوان داستان‌ها..." oninput="filterStories(this.value)">
        </div>

        <div class="table-wrap">
            <table id="storiesTable">
                <thead><tr><th width="64">شناسه</th><th width="72">ترتیب</th><th class="td-right">عنوان داستان</th><th width="160">عملیات</th></tr></thead>
                <tbody>
                <?php foreach($stories as $s): ?>
                    <tr>
                        <td><?php echo (int)$s['id']; ?></td>
                        <td><span class="badge badge-tag"><?php echo (int)($s['order_index'] ?? 0); ?></span></td>
                        <td class="td-right story-title-cell"><?php echo htmlspecialchars($s['title']); ?></td>
                        <td>
                            <button class="btn btn-blue" onclick='openEditModal(<?php echo json_encode($s, JSON_UNESCAPED_UNICODE | JSON_HEX_APOS | JSON_HEX_QUOT); ?>)'>ویرایش</button>
                            <a href="?del_story=<?php echo (int)$s['id']; ?>" class="btn btn-red" onclick="return confirm('از حذف این داستان کاملاً مطمئن هستید؟')">حذف</a>
                        </td>
                    </tr>
                <?php endforeach; ?>
                </tbody>
            </table>
        </div>
    </section>

    <!-- تب ۴: تبلیغات -->
    <section id="settings" class="tab-content <?php echo $activeTab == 'settings' ? 'active' : ''; ?>">
        <div class="section-head">
            <h2>مدیریت تبلیغات هوشمند و درآمدزایی</h2>
        </div>
        <p class="subtext">بنر تبلیغاتی اختصاصی یا لینک کانال و کمپین‌های اسپانسری را از اینجا فعال کنید تا در اپلیکیشن نمایش داده شود.</p>

        <form method="POST" enctype="multipart/form-data" class="form-card">
            <label class="check-row">
                <input type="checkbox" name="ad_active" value="1" <?php echo $ad_active ? 'checked' : ''; ?>>
                <span style="color:var(--accent); font-size:0.98rem;">نمایش فعال بنر تبلیغاتی در اپلیکیشن</span>
            </label>

            <label>عنوان تبلیغ</label>
            <input type="text" name="ad_title" value="<?php echo htmlspecialchars($ad_title); ?>" placeholder="مثال: عضویت در کانال قصه‌های شبانه">

            <label>لینک مقصد کلیک (URL همراه با https://)</label>
            <input type="url" name="ad_target_url" dir="ltr" value="<?php echo htmlspecialchars($ad_target_url); ?>" placeholder="https://t.me/yourchannel">

            <label>آپلود تصویر بنر تبلیغاتی (اختیاری)</label>
            <input type="file" name="banner_file" accept="image/*">
            <?php if(!empty($ad_banner_image)): ?>
                <div style="margin-top:12px;">
                    <span style="font-size:0.82rem; color:var(--muted);">بنر فعلی:</span><br>
                    <img src="/api/<?php echo htmlspecialchars($ad_banner_image); ?>" alt="بنر تبلیغاتی فعلی" style="max-width:300px; max-height:110px; border-radius:10px; margin-top:6px; border:1px solid var(--border);">
                </div>
            <?php endif; ?>

            <label>یا آدرس اینترنتی عکس بنر</label>
            <input type="url" name="ad_banner_image_url" dir="ltr" value="<?php echo htmlspecialchars($ad_banner_image); ?>" placeholder="https://example.com/banner.webp">

            <label>کد یا متن مکمل تبلیغات (اختیاری)</label>
            <textarea name="ad_code" rows="4" dir="ltr"><?php echo htmlspecialchars($current_ad); ?></textarea>

            <div style="margin-top:22px;">
                <button type="submit" name="save_ad" class="btn btn-gold" style="padding:13px 24px; font-size:0.96rem; width:100%;">ذخیره و به‌روزرسانی تبلیغات</button>
            </div>
        </form>
    </section>
</div>

<!-- مودال افزودن داستان -->
<div id="addStoryModal" class="modal" role="dialog" aria-modal="true">
    <div class="modal-content">
        <div class="modal-head">
            <h2>افزودن داستان جدید</h2>
            <button type="button" class="btn btn-ghost" onclick="closeModal('addStoryModal')">بستن</button>
        </div>
        <form method="POST" enctype="multipart/form-data">
            <label>عنوان داستان</label>
            <input type="text" name="title" required>

            <label>ترتیب نمایش (شماره کمتر = بالاتر)</label>
            <input type="number" name="order_index" value="1" required>

            <label>تصویر داستان (اختیاری)</label>
            <input type="file" name="image" accept="image/*">

            <label>متن کامل داستان</label>
            <textarea name="content_text" rows="12" required></textarea>

            <div class="modal-actions">
                <button type="button" class="btn btn-ghost" onclick="closeModal('addStoryModal')">انصراف</button>
                <button type="submit" name="add_story" class="btn btn-green">ثبت داستان</button>
            </div>
        </form>
    </div>
</div>

<!-- مودال ویرایش داستان -->
<div id="editStoryModal" class="modal" role="dialog" aria-modal="true">
    <div class="modal-content">
        <div class="modal-head">
            <h2>ویرایش داستان</h2>
            <button type="button" class="btn btn-ghost" onclick="closeModal('editStoryModal')">بستن</button>
        </div>
        <form method="POST" enctype="multipart/form-data">
            <input type="hidden" name="story_id" id="edit_id">
            <label>عنوان داستان</label>
            <input type="text" name="title" id="edit_title" required>

            <label>ترتیب نمایش</label>
            <input type="number" name="order_index" id="edit_order" required>

            <label>تصویر جدید داستان (اختیاری)</label>
            <input type="file" name="image" accept="image/*">

            <label>متن کامل داستان</label>
            <textarea name="content_text" id="edit_content" rows="12" required></textarea>

            <div class="modal-actions">
                <button type="button" class="btn btn-ghost" onclick="closeModal('editStoryModal')">انصراف</button>
                <button type="submit" name="edit_story" class="btn btn-blue">ذخیره تغییرات</button>
            </div>
        </form>
    </div>
</div>

<script>
    function openTab(tabName, btnEl) {
        document.querySelectorAll('.tab-content').forEach(el => el.classList.remove('active'));
        document.querySelectorAll('.tab-btn').forEach(el => el.classList.remove('active'));
        document.getElementById(tabName).classList.add('active');
        if (btnEl) btnEl.classList.add('active');
        const url = new URL(window.location);
        url.searchParams.set('tab', tabName);
        window.history.pushState({}, '', url);
    }

    function openModal(id) { document.getElementById(id).style.display = 'block'; }
    function closeModal(id) { document.getElementById(id).style.display = 'none'; }

    function openEditModal(story) {
        document.getElementById('edit_id').value = story.id;
        document.getElementById('edit_title').value = story.title || '';
        document.getElementById('edit_order').value = story.order_index || 0;
        document.getElementById('edit_content').value = story.content_text || '';
        openModal('editStoryModal');
    }

    let filterTimer;
    function filterStories(query) {
        clearTimeout(filterTimer);
        filterTimer = setTimeout(() => {
            const q = query.trim().toLowerCase();
            const rows = document.querySelectorAll('#storiesTable tbody tr');
            rows.forEach(row => {
                const title = (row.querySelector('.story-title-cell')?.textContent || '').toLowerCase();
                row.style.display = !q || title.includes(q) ? '' : 'none';
            });
        }, 200);
    }

    window.addEventListener('keydown', e => {
        if (e.key === 'Escape') {
            closeModal('addStoryModal');
            closeModal('editStoryModal');
        }
    });
</script>
</body>
</html>
