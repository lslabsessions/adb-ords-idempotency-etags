update lab_users
   set profile_version = profile_version + 1
 where user_id = 3;

commit;