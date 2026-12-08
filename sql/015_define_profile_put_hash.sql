-- Add PUT to the existing HASH ETag template for the profile
begin
    ords.define_handler(
        p_module_name => 'profile_lab',
        p_pattern     => 'users/:id/hash',
        p_method      => 'PUT',
        p_source_type => ords.source_type_plsql,
        p_source      => q'~
declare
    l_profile json_object_t;
    l_name    lab_users.display_name%type;
    l_address lab_users.street_address%type;
    l_postal  lab_users.postal_code%type;
    l_body    blob;
begin
    l_body := :body;
    l_profile := json_object_t.parse(l_body);
    l_name    := l_profile.get_string('display_name');
    l_address := l_profile.get_string('street_address');
    l_postal  := l_profile.get_string('postal_code');

    -- Keep the QUERY endpoint's version current when this shared profile changes.
    update lab_users
       set display_name    = l_name,
           street_address  = l_address,
           postal_code     = l_postal,
           profile_version = profile_version + 1
     where user_id = :id;

    if sql%rowcount = 0 then
        :status_code := 404;
    else
        :status_code := 204;
    end if;
end;~'
    );
    commit;
end;
/

select h.method, t.uri_template
from user_ords_modules m
join user_ords_templates t on t.module_id = m.id
join user_ords_handlers h on h.template_id = t.id
where m.name = 'profile_lab'
  and t.uri_template = 'users/:id/hash'
order by h.method;
