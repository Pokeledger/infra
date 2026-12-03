"""essais N LETTRE URL : envoie N demandes d'essai qui vont vers la nouvelle version.
juger HOTE SEUIL      : lit le journal de Caddy et dit si la nouvelle version se trompe trop."""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

MINIMUM = 100  # en dessous, on n'a pas assez vu pour dire que tout va bien
EN_MEME_TEMPS = 10  # une par une, un service lent allongerait la tranche jugée et cacherait une erreur


def essais(nombre, lettre, url):
    def une(_):
        # Faux jeton : il ne donne accès à rien, sa première lettre choisit seulement la place.
        demande = urllib.request.Request(url, headers={"Authorization": f"Bearer {lettre}essai-du-deploiement"})
        try:
            urllib.request.urlopen(demande, timeout=5).read()
        except Exception:
            pass  # le résultat est noté dans le journal de Caddy, c'est lui qu'on juge

    with ThreadPoolExecutor(max_workers=EN_MEME_TEMPS) as equipe:
        list(equipe.map(une, range(int(nombre))))


def juger(hote, seuil):
    vues = ratees = 0
    for ligne in sys.stdin:
        try:
            note = json.loads(ligne)
        except ValueError:
            continue
        if note.get("cible") != hote:
            continue
        vues += 1
        secourue = not note.get("servi", "").startswith(hote + ":")  # l'autre place a dû répondre
        statut = note.get("status", 0)
        ratees += secourue or statut >= 500 or statut == 0
    taux = 100 * ratees / vues if vues else 0
    print(f"{vues} demandes vers la nouvelle, {ratees} ratées ({taux:.2f} %)")
    sys.exit(0 if vues >= MINIMUM and taux <= float(seuil) else 1)


if __name__ == "__main__":
    {"essais": essais, "juger": juger}[sys.argv[1]](*sys.argv[2:])
