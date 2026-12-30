<?php
/** Retourne l'URL de redirection si l'accès est refusé, sinon null. */
function accessRedirect(string $page, ?string $role): ?string
{
    $adminOnly = ['dashboard-admin.php', 'liste-utilisateurs.php', 'ajouter-utilisateur.php', 'modifier-utilisateur.php'];
    if ($role === null) {
        return '/besoins/login.php';
    }
    if (in_array($page, $adminOnly, true) && $role !== 'Administrateur') {
        return '/besoins/index.php';
    }
    return null;
}
