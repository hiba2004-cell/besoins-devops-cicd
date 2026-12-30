<?php
use PHPUnit\Framework\TestCase;

require_once __DIR__ . '/../includes/access.php';
require_once __DIR__ . '/../includes/functions.php';

final class AppTest extends TestCase
{
    public function testAnonymeRedirigeVersLogin(): void
    {
        $this->assertSame('/besoins/login.php', accessRedirect('liste-besoins.php', null));
    }

    public function testDemandeurNAccedePasALAdministration(): void
    {
        $this->assertSame('/besoins/index.php', accessRedirect('liste-utilisateurs.php', 'Demandeur'));
        $this->assertNull(accessRedirect('liste-utilisateurs.php', 'Administrateur'));
    }

    public function testSanitizeSupprimeLesBalises(): void
    {
        $this->assertSame('alert(1)', sanitize(' <script>alert(1)</script> '));
    }

    public function testEmail(): void
    {
        $this->assertFalse(validateEmail('pas-un-email'));
    }

    public function testJetonCsrf(): void
    {
        $_SESSION = [];
        $token = generateCSRFToken();
        $this->assertTrue(verifyCSRFToken($token));
        $this->assertFalse(verifyCSRFToken('faux'));
    }
}
