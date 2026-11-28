-- =====================================================================
-- Projet SBD : Securite des bases de donnees transactionnelles
-- Groupe 7 | Professeur : Ali KARTIT
-- Script 02 : Demo 3 - SQL Injection : CORRECTION
--
-- Responsable : Membre 2
-- Ordre d'execution : 00_creation_BankSecure.sql PUIS ce script.
--
-- Deux protections combinees ("defense en profondeur") :
--   1) Validation des entrees (on rejette ce qui ne ressemble pas
--      a un email ou un CIN AVANT d'executer quoi que ce soit).
--   2) Requete parametree avec sp_executesql (SQL Server separe le
--      CODE SQL des DONNEES : un parametre ne peut jamais devenir
--      du code, meme s'il contient des caracteres SQL).
-- =====================================================================

USE BankSecure;
GO

-- ---------------------------------------------------------------------
-- PROCEDURE DE RECHERCHE SECURISEE
-- ---------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_RechercherClientSecurise
    @email NVARCHAR(150),
    @cin   NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- ----------------------------------------------------------
        -- ETAPE 1 : VALIDATION DES ENTREES (premiere barriere)
        -- Un payload comme ' OR 1=1 -- ne respecte pas ces formats
        -- et est donc rejete avant meme d'atteindre la requete.
        -- ----------------------------------------------------------
        IF @email NOT LIKE N'_%@_%._%' OR LEN(@email) > 150
        BEGIN
            PRINT N'Email invalide : requete bloquee avant execution.';
            RETURN;
        END

        IF @cin NOT LIKE N'[A-Z][A-Z][0-9][0-9][0-9][0-9][0-9][0-9]'
        BEGIN
            PRINT N'CIN invalide (format attendu : 2 lettres + 6 chiffres).';
            PRINT N'Requete bloquee avant execution.';
            RETURN;
        END

        -- ----------------------------------------------------------
        -- ETAPE 2 : REQUETE PARAMETREE (deuxieme barriere)
        -- Le texte SQL est fixe. @email et @cin sont transmis comme
        -- DONNEES : impossible de les faire interpreter comme du SQL.
        -- ----------------------------------------------------------
        DECLARE @sql NVARCHAR(MAX) = N'
            SELECT id, nom, CIN, email
            FROM dbo.Clients
            WHERE email = @p_email AND CIN = @p_cin;';

        DECLARE @parametres NVARCHAR(200) =
            N'@p_email NVARCHAR(150), @p_cin NVARCHAR(20)';

        EXEC sys.sp_executesql
            @sql, @parametres,
            @p_email = @email, @p_cin = @cin;

        IF @@ROWCOUNT = 1
            PRINT N'>>> ACCES AUTORISE : 1 client trouve (comportement normal)';
        ELSE
            PRINT N'>>> ACCES REFUSE : aucun resultat';
    END TRY
    BEGIN CATCH
        PRINT N'Erreur geree proprement : ' + ERROR_MESSAGE();
    END CATCH
END
GO

SELECT N'Professeur : Ali KARTIT' AS Trace;
GO

-- ---------------------------------------------------------------------
-- TEST 1 : recherche normale (doit fonctionner comme avant)
-- ---------------------------------------------------------------------
PRINT N'=== TEST 1 : recherche normale ===';

EXEC dbo.usp_RechercherClientSecurise
     @email = N'yassine.elamrani@example.com',
     @cin   = N'AB123456';

SELECT N'Professeur : Ali KARTIT' AS Trace;
GO

-- ---------------------------------------------------------------------
-- TEST 2 : meme payload que la demo d'attaque (confidentialite)
-- Attendu : bloque par la validation (format d'email invalide),
-- donc la requete SQL n'est meme pas executee.
-- ---------------------------------------------------------------------
PRINT N'=== TEST 2 : meme payload qu''en attaque (confidentialite) ===';

EXEC dbo.usp_RechercherClientSecurise
     @email = N''' OR 1=1 --',
     @cin   = N'peu importe';

SELECT N'Professeur : Ali KARTIT' AS Trace;
GO

-- ---------------------------------------------------------------------
-- TEST 3 : meme payload d'atteinte a l'integrite (requete empilee)
-- Attendu : bloque par la validation. Le solde du compte 1 ne bouge pas.
-- ---------------------------------------------------------------------
PRINT N'=== TEST 3 : meme payload qu''en attaque (integrite) ===';

SELECT id, solde AS solde_avant FROM dbo.Comptes WHERE id = 1;  -- attendu : 1000.00

EXEC dbo.usp_RechercherClientSecurise
     @email = N''' ; UPDATE dbo.Comptes SET solde = 999999 WHERE id = 1; --',
     @cin   = N'peu importe';

SELECT id, solde AS solde_apres FROM dbo.Comptes WHERE id = 1;  -- attendu : 1000.00 (inchange)

SELECT N'Professeur : Ali KARTIT' AS Trace;
GO

-- ---------------------------------------------------------------------
-- BILAN COMPARATIF : vulnerable vs securise
-- ---------------------------------------------------------------------
SELECT N'Test normal'                 AS scenario, N'1 resultat'              AS vulnerable, N'1 resultat'  AS securise
UNION ALL
SELECT N'Injection (confidentialite)',             N'5 resultats (fuite)',                  N'0 resultat (bloque)'
UNION ALL
SELECT N'Injection (integrite)',                   N'solde modifie (999999.00)',            N'solde inchange (1000.00)';

SELECT N'Professeur : Ali KARTIT' AS Trace;
GO