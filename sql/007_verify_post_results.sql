-- Profiles created without an Idempotency-Key are shown in the result
select u.user_id,
       u.display_name,
       u.postal_code,
       r.idempotency_key
from lab_users u
left join lab_user_requests r on r.user_id = u.user_id
order by u.user_id;
