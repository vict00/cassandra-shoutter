# TP Cassandra – Shoutter

Victorian DA CUNHA – 23/12/2026

Dépôt GitHub, avec les captures des résultats : https://github.com/vict00/cassandra-shoutter

## II. Prise en main

Le CREATE TABLE de `users` est dans `schema.cql`.

### Question 1

**Question :** Que signifie `'dc1': 3` ? Votre cluster a trois nœuds : lesquels posséderont le compte `batman` ?

C'est le facteur de réplication (RF). Chaque donnée est copiée 3 fois dans le datacenter `dc1`. Comme on a justement 3 nœuds, chacun possède tout, donc le compte `batman` est sur cass1, cass2 et cass3.

On le voit avec `nodetool` : chaque nœud est à 100 %, et les trois adresses sortent pour `batman`.

![Q1](captures/q01.png)

### Question 2

**Question :** Pourquoi, avec Cassandra, les 10 comptes ne sont-ils pas dans l'ordre alphabétique ?

Parce que Cassandra range les lignes par token et pas par nom. Le token est un très grand nombre calculé à partir de la clé de partition avec une fonction de hachage, il n'a aucun rapport avec l'ordre alphabétique. Dans la capture, on voit que ce sont les tokens qui sont dans l'ordre croissant.

![Q2](captures/q02.png)

### Question 3

**Question :** Dans la table `users`, quelle est la clé de partition ? Quelle est la clé primaire ? Pourquoi est-ce la même colonne ?

C'est `username` pour les deux. Il n'y a pas de clé de clustering dans cette table, donc un tiroir contient un seul dossier (le compte) et donner le tiroir suffit pour trouver la ligne.

## III. Les surprises de CQL

### Question 4

**Question :** Combien de lignes voyez-vous ? Y a-t-il eu une erreur ? Que sont devenus le nom d'Alice et le contenu de `publisher` ?

Ma prédiction : deux lignes, une pour Alice et une pour Bob.

Je me suis trompé : il y a une seule ligne, et aucune erreur. `username` est la clé primaire, donc il ne peut y avoir qu'une ligne par pseudo. Le nom d'Alice a été remplacé par Bob et il est perdu. Par contre `publisher` contient toujours « Master 1 », parce que l'INSERT de Bob ne cite pas cette colonne et que Cassandra n'écrit que les colonnes citées.

![Q4](captures/q04.png)

### Question 5

**Question :** Comment s'appelle le comportement de l'INSERT de Bob ?

C'est un upsert (update + insert). Cassandra ne vérifie pas si la clé existe déjà, donc la même commande sert à créer ou à remplacer.

### Question 6

**Question :** Que vaut `[applied]` ? Chloé a-t-elle pris le pseudo ?

`[applied]` vaut `False`. Chloé n'a pas eu le pseudo car la ligne existait déjà. Rien n'a été écrit et c'est toujours Bob.

![Q6](captures/q06.png)

### Question 7

**Question :** Comment s'appelle ce type de transaction ? Pourquoi ne faut-il pas toujours mettre `IF NOT EXISTS` ? Donnez une action de Shoutter où c'est utile, et une où c'est inutile.

C'est une transaction légère (LWT, lightweight transaction). Elle est plus lente, parce que les nœuds font plusieurs échanges pour se mettre d'accord avant d'écrire, et il lui faut une majorité de copies. On la garde donc pour les cas où c'est nécessaire.

C'est utile pour l'inscription, car un pseudo doit être unique. C'est inutile pour publier un shout : son `shout_id` est toujours nouveau, donc on n'écrase rien.

### Question 8

**Question :** Et en SQL ? Chloé tape le même INSERT, sans `IF NOT EXISTS`, dans une table dont `username` est la clé primaire. Que se passe-t-il ? Pourquoi cette vérification coûte-t-elle moins cher qu'avec Cassandra ?

L'INSERT est refusé avec une erreur de clé dupliquée et la ligne de Bob reste. C'est moins cher parce qu'un seul serveur a la table et qu'il lui suffit de regarder dans son index. Cassandra n'a pas de maître, donc plusieurs nœuds doivent se mettre d'accord en passant par le réseau.

### Question 9

**Question :** À quoi sert le TTL ? Shoutter envoie un code de connexion par SMS, valable 10 minutes. Quelle valeur de TTL faut-il mettre ? Que faudrait-il faire sans TTL ? Trouvez un autre exemple pour Shoutter.

Le TTL (time to live) donne une durée de vie à une donnée, en secondes. Une fois le temps écoulé, elle s'efface toute seule.

Pour le code SMS il faut `USING TTL 600`, car 10 minutes font 600 secondes. Sans TTL, il faudrait enregistrer la date d'expiration, la vérifier à chaque lecture et supprimer les vieux codes soi-même.

Autre exemple pour Shoutter : un shout éphémère visible 24 heures (`USING TTL 86400`).

Dans la capture, le SELECT est relancé environ toutes les 20 secondes. Le TTL passe de 60 à 40 puis à 15, et ensuite la ligne n'est plus là.

![Q9](captures/q09.png)

### Question 10

**Question :** Recopiez le tableau complété. Puis énoncez, en une phrase, la règle qui explique tous les refus.

| N° | Requête | Prédiction | Résultat | En SQL ? |
|---|---|---|---|---|
| 1 | `SELECT * FROM users WHERE username IN ('batman', 'storm');` | Refusée | Passe (2 lignes) | Oui |
| 2 | `SELECT * FROM users WHERE publisher = 'Marvel Comics';` | Refusée | Refusée | Oui |
| 3 | `SELECT * FROM users ORDER BY created_at DESC LIMIT 10;` | Passe | Refusée | Oui |
| 4 | `UPDATE users SET publisher = 'DC' WHERE publisher = 'DC Comics';` | Refusée | Refusée | Oui |

Si on ne donne pas la clé de partition (ici `username`), Cassandra ne sait pas quel tiroir ouvrir et refuse la requête.

Je me suis trompé sur la 1 et la 3. La 1 passe car `IN` donne deux clés de partition, donc deux tiroirs à ouvrir. La 3 est refusée car on ne donne aucune clé, il faudrait lire toute la table pour la trier.

![Q10](captures/q10.png)

### Question 11

**Question :** Pourquoi Cassandra refuse-t-elle des requêtes que SQL accepte ? Pour répondre, imaginez une table de plusieurs milliards de lignes, répartie sur 100 serveurs.

Sans la clé de partition, il faudrait ouvrir tous les tiroirs des 100 serveurs et lire des milliards de lignes avant de filtrer ou de trier. Ce serait beaucoup trop long, donc Cassandra refuse. En SQL la table est en général sur un seul serveur, qui peut la parcourir en entier même si c'est lent.

## IV. Modéliser à partir des requêtes

### Question 12

**Question :** Complétez ce tableau pour les trois tables.

| Table | Je donne… (clé de partition) | Je trie par… (clustering) | PRIMARY KEY |
|---|---|---|---|
| `following` | `username` | `followed` | `((username), followed)` |
| `followers` | `username` | `follower` | `((username), follower)` |
| `shouts_by_user` | `username, month` | `shout_id` (DESC) | `((username, month), shout_id)` |

Les CREATE TABLE de ces trois tables sont dans `schema.cql`.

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

R3 lit seulement le tiroir de décembre, et il n'y a que 8 shouts dedans. L'application doit refaire la requête sur le mois d'avant, et ainsi de suite jusqu'à en avoir 20. Pour storm il y en a 8 en décembre, 5 en novembre et 6 en octobre. Ça fait 19, donc il faut aller jusqu'à septembre.

![Q13](captures/q13.png)

### Question 14

**Question :** Combien d'écritures faut-il ? Donnez-les, exécutez-les, puis vérifiez les deux tables. Pourquoi garder deux tables pour la même information ?

Il en faut deux, une par table :

```
INSERT INTO following (username, followed) VALUES ('etudiant_1', 'storm');
INSERT INTO followers (username, follower) VALUES ('storm', 'etudiant_1');
```

On garde les deux tables parce qu'on pose deux questions différentes, « qui ce compte suit-il ? » et « qui suit ce compte ? », et que la clé de partition n'est pas la même. Avec une seule table, il faudrait ouvrir tous les tiroirs pour répondre à l'une des deux.

![Q14](captures/q14.png)

### Question 15

**Question :** Pour chaque proposition : que se passe-t-il si Shoutter a un million d'utilisateurs très actifs ? Pourquoi `((username, month), shout_id)` est-elle meilleure ?

- `((month), shout_id)` : tous les shouts du mois vont dans le même tiroir, donc sur les mêmes nœuds. Ça fait un point chaud.
- `((username), shout_id)` : c'est bien réparti, mais le tiroir d'un compte très actif grossit sans fin.

Avec `((username, month), shout_id)`, on a un tiroir par compte et par mois. Les écritures restent bien réparties et un tiroir ne grossit plus une fois le mois fini.

### Question 16

**Question :** Après le chargement de `follows.csv` dans sa table, combien de followers Batman aurait-il ? Cassandra afficherait-elle une erreur ? Expliquez avec l'image des tiroirs.

Batman aurait un seul follower au lieu de 5006, sans aucune erreur. Comme `follower` n'est pas dans la clé, le tiroir `batman` n'a de place que pour un dossier. Chaque follower chargé remplace celui d'avant (upsert) et il ne reste que le dernier.

## V. Arrêter des serveurs

### Question 17

**Question :** Complétez le tableau avec les résultats réels. Où vous êtes-vous trompés, et pourquoi ? En ONE, avec deux nœuds arrêtés, êtes-vous sûrs de lire la dernière valeur ?

Mes prédictions :

| Nœuds arrêtés | ONE (1 réponse) | QUORUM (2 réponses) | ALL (3 réponses) |
|---|---|---|---|
| Aucun | oui | oui | oui |
| cass3 | oui | non | non |
| cass3 et cass2 | oui | non | non |

Résultats réels :

| Nœuds arrêtés | ONE (1 réponse) | QUORUM (2 réponses) | ALL (3 réponses) |
|---|---|---|---|
| Aucun | oui | oui | oui |
| cass3 | oui | oui | non |
| cass3 et cass2 | oui | non | non |

Je me suis trompé sur QUORUM avec cass3 arrêté. Je pensais que la lecture échouait dès qu'un nœud était arrêté, alors que QUORUM demande seulement 2 copies sur 3. La lecture marche tant qu'il reste assez de copies allumées pour le niveau demandé.

En ONE avec deux nœuds arrêtés, on n'est pas sûr de lire la dernière valeur, car le seul nœud qui répond peut être en retard et Cassandra ne prévient pas.

Avec cass3 arrêté :

![Q17, un nœud arrêté](captures/q17_1_noeud_arrete.png)

Avec cass3 et cass2 arrêtés :

![Q17, deux nœuds arrêtés](captures/q17_2_noeuds_arretes.png)

### Question 18

**Question :** Laquelle des deux écritures réussit ? Pourquoi l'autre échoue-t-elle, alors que le niveau est ONE ?

L'écriture simple (`essai_simple`) réussit car en ONE une seule copie suffit. Celle avec `IF NOT EXISTS` échoue. C'est une transaction légère, donc il lui faut une majorité de copies (2 sur 3) même si le niveau est ONE, et il n'en reste qu'une.

![Q18](captures/q18.png)

### Question 19

**Question :** Pour chaque action, choisissez ONE ou QUORUM et justifiez en une phrase : (a) afficher le fil d'actualité ; (b) vérifier un mot de passe qui vient d'être changé ; (c) afficher le nombre de « j'aime ». Pour (b), le choix du niveau en lecture suffit-il ?

- (a) ONE, c'est plus rapide et ce n'est pas grave si un shout arrive un peu plus tard.
- (b) QUORUM, sinon on peut lire une valeur ancienne et l'ancien mot de passe marcherait encore.
- (c) ONE, car le nombre peut être un peu en retard sans que ça gêne.

Pour (b), choisir le niveau en lecture ne suffit pas, il faut aussi écrire en QUORUM. Comme ça W + R = 2 + 2 = 4, c'est plus grand que RF = 3, donc au moins un des nœuds lus est à jour.

## VI. Pour les binômes rapides

### 6.1 Chercher par éditeur

**Question :** Pourquoi un index SAI n'est-il pas une bonne solution pour une requête très fréquente ?

```
CREATE INDEX ON users (publisher) USING 'sai';
```

Avec l'index, la requête 2 passe et trouve 269 comptes Marvel. Mais on ne donne toujours pas la clé de partition, donc sur un grand cluster il faudrait interroger beaucoup de nœuds à chaque fois. Si la requête est fréquente, il vaut mieux créer une autre table avec `publisher` comme clé de partition.

![6.1](captures/p6_1_index.png)

### 6.2 Aucun maître

**Question :** Arrêtez cass1, ouvrez cqlsh sur cass2 et lisez le compte `batman`. Qu'est-ce que cela prouve ?

La lecture marche sur cass2 alors que cass1 est arrêté. Il n'y a donc pas de maître, tous les nœuds ont le même rôle et aucun n'est un point de défaillance unique.

![6.2](captures/p6_2_sans_maitre.png)

### 6.3 Voir les classeurs

**Question :** Lancez ces deux commandes, ajoutez un compte, puis recommencez. Que remarquez-vous ?

Il y a un fichier de plus (`nb-7`) et les anciens sont toujours là. Une SSTable n'est jamais modifiée, donc le nouveau compte est allé dans une nouvelle. La compaction les fusionnera plus tard.

![6.3](captures/p6_3_sstables.png)
