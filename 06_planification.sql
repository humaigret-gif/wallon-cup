-- 06 : LANCE L'ENVOI AUTOMATIQUE TOUTES LES 5 MINUTES
-- Avant de lancer : remplace les DEUX valeurs entre <...> (les garder entre apostrophes) :
--   <URL_DU_PROJET>  ex : https://abcdefghij.supabase.co   (le même que VITE_SUPABASE_URL dans Vercel)
--   <CRON_SECRET>    la valeur du fichier de clés secrètes
create extension if not exists pg_net;
create extension if not exists pg_cron;

select cron.schedule(
  'rappels-pronos',
  '*/5 * * * *',
  $$ select net.http_post(
       url := 'https://ycsbtdeyuskdlgxftyru.supabase.co/functions/v1/send-reminders',
       headers := jsonb_build_object('Content-Type','application/json','x-cron-secret','sb_publishable_X0Droc8khbwzV3TeE117bQ_C-724wuQ'),
       body := '{}'::jsonb
     ); $$
);

-- Pour l'arrêter un jour :  select cron.unschedule('rappels-pronos');
