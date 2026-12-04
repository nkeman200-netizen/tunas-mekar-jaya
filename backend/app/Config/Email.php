<?php

namespace Config;

use CodeIgniter\Config\BaseConfig;

class Email extends BaseConfig
{
    public string $fromEmail  = '';
    public string $fromName   = '';
    public string $recipients = '';

    /**
     * The "user agent"
     */
    public string $userAgent = 'CodeIgniter';

    /**
     * The mail sending protocol: mail, sendmail, smtp
     */
    public string $protocol = 'mail';

    /**
     * The server path to Sendmail.
     */
    public string $mailPath = '/usr/sbin/sendmail';

    /**
     * SMTP Server Hostname
     */
    public string $SMTPHost = '';

    /**
     * Which SMTP authentication method to use: login, plain
     */
    public string $SMTPAuthMethod = 'login';

    /**
     * SMTP Username
     */
    public string $SMTPUser = '';

    /**
     * SMTP Password
     */
    public string $SMTPPass = '';

    /**
     * SMTP Port
     */
    public int $SMTPPort = 25;

    /**
     * SMTP Timeout (in seconds)
     */
    public int $SMTPTimeout = 5;

    /**
     * Enable persistent SMTP connections
     */
    public bool $SMTPKeepAlive = false;

    /**
     * SMTP Encryption.
     *
     * @var string '', 'tls' or 'ssl'. 'tls' will issue a STARTTLS command
     *             to the server. 'ssl' means implicit SSL. Connection on port
     *             465 should set this to ''.
     */
    public string $SMTPCrypto = 'tls';

    /**
     * Enable word-wrap
     */
    public bool $wordWrap = true;

    /**
     * Character count to wrap at
     */
    public int $wrapChars = 76;

    /**
     * Type of mail, either 'text' or 'html'
     */
    public string $mailType = 'text';

    /**
     * Character set (utf-8, iso-8859-1, etc.)
     */
    public string $charset = 'UTF-8';

    /**
     * Whether to validate the email address
     */
    public bool $validate = false;

    /**
     * Email Priority. 1 = highest. 5 = lowest. 3 = normal
     */
    public int $priority = 3;

    /**
     * Newline character. (Use “\r\n” to comply with RFC 822)
     */
    public string $CRLF = "\r\n";

    /**
     * Newline character. (Use “\r\n” to comply with RFC 822)
     */
    public string $newline = "\r\n";

    /**
     * Enable BCC Batch Mode.
     */
    public bool $BCCBatchMode = false;

    /**
     * Number of emails in each BCC batch
     */
    public int $BCCBatchSize = 200;

    /**
     * Enable notify message from server
     */
    public bool $DSN = false;

    public function __construct()
    {
        parent::__construct();

        $driver = strtolower(trim((string) env('MAIL_DRIVER', 'smtp')));
        if ($driver === 'smtp') {
            $this->protocol = 'smtp';
        }

        $fromEmail = trim((string) env('MAIL_FROM_EMAIL', ''));
        if ($fromEmail !== '') {
            $this->fromEmail = $fromEmail;
        }

        $fromName = trim((string) env('MAIL_FROM_NAME', ''));
        if ($fromName !== '') {
            $this->fromName = $fromName;
        }

        $smtpHost = trim((string) env('SMTP_HOST', ''));
        if ($smtpHost !== '') {
            $this->SMTPHost = $smtpHost;
        }

        $smtpUser = (string) env('SMTP_USER', '');
        if ($smtpUser !== '') {
            $this->SMTPUser = $smtpUser;
        }

        $smtpPass = (string) env('SMTP_PASS', '');
        if ($smtpPass !== '') {
            $this->SMTPPass = $smtpPass;
        }

        $rawPort        = (int) env('SMTP_PORT', 587);
        $this->SMTPPort = $rawPort > 0 ? $rawPort : 587;

        $smtpCrypto = strtolower(trim((string) env('SMTP_CRYPTO', 'tls')));
        if (in_array($smtpCrypto, ['', 'tls', 'ssl'], true)) {
            $this->SMTPCrypto = $smtpCrypto;
        }
    }
}
