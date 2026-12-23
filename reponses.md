# TP Cassandra – Shoutter

Victorian DA CUNHA – 23/12/2026

## II. Prise en main

### Question 1

**Question :** Que signifie `'dc1': 3` ? Votre cluster a trois nœuds : lesquels posséderont le compte `batman` ?

`'dc1': 3` est le facteur de réplication (RF) : chaque donnée est copiée 3 fois dans le datacenter `dc1`. Comme le cluster n'a que 3 nœuds, chaque nœud possède tout. Le compte `batman` est donc sur cass1, cass2 et cass3.

On le vérifie avec `nodetool` : chaque nœud possède 100 % des données, et les trois adresses sont données pour `batman`.

![Q1](captures/q01.png)

### 2.5 Créer la table des comptes

```
CREATE TABLE users (
  username     text PRIMARY KEY,
  display_name text,
  hero_name    text,
  publisher    text,
  created_at   timestamp
);
```

### 2.7 Afficher les comptes

```
SELECT username, display_name, publisher FROM users LIMIT 10;
SELECT username, display_name, publisher FROM users WHERE username = 'batman';
```

### Question 2

**Question :** Pourquoi, avec Cassandra, les 10 comptes ne sont-ils pas dans l'ordre alphabétique ?

Parce que les lignes sont rangées par token, pas par nom. La clé de partition passe dans une fonction de hachage, qui donne un très grand nombre : son token. Ce nombre n'a aucun rapport avec l'ordre alphabétique. Dans la capture, les tokens sont bien dans l'ordre croissant.

![Q2](captures/q02.png)

### Question 3

**Question :** Dans la table `users`, quelle est la clé de partition ? Quelle est la clé primaire ? Pourquoi est-ce la même colonne ?

La clé de partition est `username`, et la clé primaire aussi. C'est la même colonne parce qu'il n'y a pas de clé de clustering : chaque tiroir ne contient qu'un seul dossier, le compte. Le tiroir suffit donc pour désigner une seule ligne.

## III. Les surprises de CQL

### Question 4

**Question :** Combien de lignes voyez-vous ? Y a-t-il eu une erreur ? Que sont devenus le nom d'Alice et le contenu de `publisher` ?

Prédiction (d'après le cours) : pas d'erreur, Bob remplace Alice.

On voit une seule ligne et il n'y a eu aucune erreur. Le nom d'Alice est perdu, remplacé par Bob. `publisher` contient toujours « Master 1 », car l'INSERT de Bob ne cite pas cette colonne : seules les colonnes citées sont écrites.

![Q4](captures/q04.png)

### Question 5

**Question :** Comment s'appelle le comportement de l'INSERT de Bob ?

C'est un upsert (update + insert). Cassandra écrit sans vérifier si la clé existe déjà : créer ou remplacer, c'est la même commande.

### Question 6

**Question :** Que vaut `[applied]` ? Chloé a-t-elle pris le pseudo ?

`[applied]` vaut `False`. Chloé n'a pas pris le pseudo : la ligne existait déjà, donc rien n'a été écrit, et c'est toujours Bob.

![Q6](captures/q06.png)

### Question 7

**Question :** Comment s'appelle ce type de transaction ? Pourquoi ne faut-il pas toujours mettre `IF NOT EXISTS` ? Donnez une action de Shoutter où c'est utile, et une où c'est inutile.

C'est une transaction légère (LWT, lightweight transaction). Il ne faut pas toujours la mettre car elle est plus lente : les nœuds doivent d'abord se mettre d'accord, avec plusieurs échanges. Il lui faut aussi une majorité de copies.

- Utile : l'inscription, car un pseudo doit être unique.
- Inutile : publier un shout, car son `shout_id` est toujours nouveau. Il n'y a rien à écraser.

### Question 8

**Question :** Et en SQL ? Chloé tape le même INSERT, sans `IF NOT EXISTS`, dans une table dont `username` est la clé primaire. Que se passe-t-il ? Pourquoi cette vérification coûte-t-elle moins cher qu'avec Cassandra ?

L'INSERT est refusé avec une erreur de clé dupliquée, et la ligne de Bob est conservée. Cela coûte moins cher car un seul serveur a la table : il regarde dans son index si la clé existe, sans demander à personne. Avec Cassandra, il n'y a pas de maître, donc plusieurs nœuds doivent se mettre d'accord à travers le réseau.

### Question 9

**Question :** À quoi sert le TTL ? Shoutter envoie un code de connexion par SMS, valable 10 minutes. Quelle valeur de TTL faut-il mettre ? Que faudrait-il faire sans TTL ? Trouvez un autre exemple pour Shoutter.

Le TTL (time to live) est la durée de vie d'une donnée, en secondes. À la fin, elle s'efface toute seule.

- Pour le code SMS : `USING TTL 600` (10 × 60 secondes).
- Sans TTL : il faudrait enregistrer la date d'expiration, la vérifier à chaque lecture, et supprimer soi-même les vieux codes.
- Autre exemple : un shout éphémère visible 24 heures (`USING TTL 86400`).

Dans la capture, le SELECT est relancé environ toutes les 20 secondes : 60, 40, 15, puis la ligne a disparu.

![Q9](captures/q09.png)

### Question 10

**Question :** Recopiez le tableau complété. Puis énoncez, en une phrase, la règle qui explique tous les refus.

Les prédictions sont faites d'après le cours (diapo 16).

| N° | Requête | Prédiction | Résultat | En SQL ? |
|---|---|---|---|---|
| 1 | `SELECT * FROM users WHERE username IN ('batman', 'storm');` | Passe | Passe (2 lignes) | Oui |
| 2 | `SELECT * FROM users WHERE publisher = 'Marvel Comics';` | Refusée | Refusée | Oui |
| 3 | `SELECT * FROM users ORDER BY created_at DESC LIMIT 10;` | Refusée | Refusée | Oui |
| 4 | `UPDATE users SET publisher = 'DC' WHERE publisher = 'DC Comics';` | Refusée | Refusée | Oui |

La règle : il faut donner la clé de partition (ici `username`), sinon Cassandra ne sait pas quel tiroir ouvrir et refuse la requête.

![Q10](captures/q10.png)

### Question 11

**Question :** Pourquoi Cassandra refuse-t-elle des requêtes que SQL accepte ? Pour répondre, imaginez une table de plusieurs milliards de lignes, répartie sur 100 serveurs.

Sans la clé de partition, il faudrait ouvrir tous les tiroirs sur les 100 serveurs, lire des milliards de lignes, puis les filtrer ou les trier. Ce serait beaucoup trop long, donc Cassandra préfère refuser. Une base SQL accepte car sa table est en général sur un seul serveur : elle peut la parcourir en entier, même si c'est lent.

## IV. Modéliser à partir des requêtes

### Question 12

**Question :** Complétez ce tableau pour les trois tables.

| Table | Je donne… (clé de partition) | Je trie par… (clustering) | PRIMARY KEY |
|---|---|---|---|
| `following` | `username` | `followed` | `((username), followed)` |
| `followers` | `username` | `follower` | `((username), follower)` |
| `shouts_by_user` | `username, month` | `shout_id` (DESC) | `((username, month), shout_id)` |

Les trois tables créées :

```
CREATE TABLE following (
  username text,
  followed text,
  PRIMARY KEY ((username), followed)
);

CREATE TABLE followers (
  username text,
  follower text,
  PRIMARY KEY ((username), follower)
);

CREATE TABLE shouts_by_user (
  username text,
  month    text,
  shout_id timeuuid,
  body     text,
  PRIMARY KEY ((username, month), shout_id)
) WITH CLUSTERING ORDER BY (shout_id DESC);
```

### Question 13

**Question :** Donnez vos trois requêtes. R3 ne renvoie que 8 lignes au lieu de 20 : que doit faire l'application pour en afficher 20 ?

```
-- R1
SELECT followed FROM following WHERE username = 'storm';
-- R2
SELECT count(*) FROM followers WHERE username = 'batman';
-- R3
SELECT toTimestamp(shout_id), body FROM shouts_by_user
  WHERE username = 'storm' AND month = '2026-12' LIMIT 20;
```

R3 ne lit que le tiroir de décembre, qui contient 8 shouts. L'application doit relancer la requête sur le mois précédent, et continuer jusqu'à en avoir 20. Pour storm, il y a 8 shouts en décembre, 5 en novembre et 6 en octobre, soit 19 : il faut donc remonter jusqu'à septembre.

![Q13](captures/q13.png)

### Question 14

**Question :** Combien d'écritures faut-il ? Donnez-les, exécutez-les, puis vérifiez les deux tables. Pourquoi garder deux tables pour la même information ?

Il faut deux écritures, une par table :

```
INSERT INTO following (username, followed) VALUES ('etudiant_1', 'storm');
INSERT INTO followers (username, follower) VALUES ('storm', 'etudiant_1');
```

On garde deux tables car il y a deux questions : « qui ce compte suit-il ? » et « qui suit ce compte ? ». Chacune a besoin de sa propre clé de partition. Avec une seule table, une des deux questions obligerait à ouvrir tous les tiroirs.

![Q14](captures/q14.png)

### Question 15

**Question :** Pour chaque proposition : que se passe-t-il si Shoutter a un million d'utilisateurs très actifs ? Pourquoi `((username, month), shout_id)` est-elle meilleure ?

- `((month), shout_id)` : tous les shouts du mois vont dans un seul tiroir, donc sur les mêmes nœuds. C'est un point chaud.
- `((username), shout_id)` : c'est bien réparti, mais le tiroir d'un compte très actif grossit sans fin.

`((username, month), shout_id)` est meilleure car il y a un tiroir par compte et par mois : les écritures sont bien réparties, et chaque tiroir arrête de grossir à la fin du mois.

### Question 16

**Question :** Après le chargement de `follows.csv` dans sa table, combien de followers Batman aurait-il ? Cassandra afficherait-elle une erreur ? Expliquez avec l'image des tiroirs.

Batman aurait un seul follower au lieu de 5006, et il n'y aurait aucune erreur. Sans `follower` dans la clé, le tiroir `batman` ne contient qu'un seul dossier. Chaque nouveau follower remplace le précédent (upsert), et seul le dernier écrit reste.

## V. Arrêter des serveurs

### Question 17

**Question :** Complétez le tableau avec les résultats réels. Où vous êtes-vous trompés, et pourquoi ? En ONE, avec deux nœuds arrêtés, êtes-vous sûrs de lire la dernière valeur ?

Prédictions (d'après le cours, diapo 31) :

| Nœuds arrêtés | ONE (1 réponse) | QUORUM (2 réponses) | ALL (3 réponses) |
|---|---|---|---|
| Aucun | oui | oui | oui |
| cass3 | oui | oui | non |
| cass3 et cass2 | oui | non | non |

Résultats réels :

| Nœuds arrêtés | ONE (1 réponse) | QUORUM (2 réponses) | ALL (3 réponses) |
|---|---|---|---|
| Aucun | oui | oui | oui |
| cass3 | oui | oui | non |
| cass3 et cass2 | oui | non | non |

Il n'y a pas d'écart avec les prédictions : la lecture réussit s'il reste assez de copies en marche pour le niveau demandé.

En ONE, avec deux nœuds arrêtés, on n'est pas sûr de lire la dernière valeur. Le seul nœud qui répond peut être en retard, et Cassandra ne prévient pas.

Avec cass3 arrêté :

![Q17, un nœud arrêté](captures/q17_1_noeud_arrete.png)

Avec cass3 et cass2 arrêtés :

![Q17, deux nœuds arrêtés](captures/q17_2_noeuds_arretes.png)

### Question 18

**Question :** Laquelle des deux écritures réussit ? Pourquoi l'autre échoue-t-elle, alors que le niveau est ONE ?

L'écriture simple (`essai_simple`) réussit : en ONE, une seule copie suffit. L'inscription avec `IF NOT EXISTS` échoue, car c'est une transaction légère : il lui faut toujours une majorité de copies (2 sur 3), même en ONE. Ici, il n'en reste qu'une.

![Q18](captures/q18.png)

### Question 19

**Question :** Pour chaque action, choisissez ONE ou QUORUM et justifiez en une phrase : (a) afficher le fil d'actualité ; (b) vérifier un mot de passe qui vient d'être changé ; (c) afficher le nombre de « j'aime ». Pour (b), le choix du niveau en lecture suffit-il ?

- (a) ONE : ce n'est pas grave si un shout arrive un peu plus tard, et c'est plus rapide.
- (b) QUORUM : avec une valeur ancienne, l'ancien mot de passe marcherait encore.
- (c) ONE : un nombre un peu en retard n'est pas grave.

Pour (b), la lecture seule ne suffit pas : il faut aussi écrire en QUORUM. On a alors W + R = 2 + 2 = 4, plus grand que RF = 3, donc au moins un des nœuds lus est à jour.

## VI. Pour les binômes rapides

### 6.1 Chercher par éditeur

**Question :** Pourquoi un index SAI n'est-il pas une bonne solution pour une requête très fréquente ?

```
CREATE INDEX ON users (publisher) USING 'sai';
```

Avec l'index, la requête 2 passe et trouve 269 comptes Marvel. Mais elle ne donne toujours pas la clé de partition : sur un grand cluster, il faut donc interroger beaucoup de nœuds à chaque fois. Pour une requête fréquente, il vaut mieux une autre table dont la clé de partition est `publisher`.

![6.1](captures/p6_1_index.png)

### 6.2 Aucun maître

**Question :** Arrêtez cass1, ouvrez cqlsh sur cass2 et lisez le compte `batman`. Qu'est-ce que cela prouve ?

La lecture marche sur cass2 alors que cass1 est arrêté. Cela prouve qu'il n'y a pas de maître : tous les nœuds jouent le même rôle, et aucun n'est un point de défaillance unique.

![6.2](captures/p6_2_sans_maitre.png)

### 6.3 Voir les classeurs

**Question :** Lancez ces deux commandes, ajoutez un compte, puis recommencez. Que remarquez-vous ?

Il y a un fichier de plus (`nb-7`), et les anciens sont toujours là. Le nouveau compte a été écrit dans une nouvelle SSTable : une SSTable n'est jamais modifiée. La compaction les fusionnera plus tard.

![6.3](captures/p6_3_sstables.png)
