declare
    -- Both GET handlers return the same profile JSON as users/:id/hash
    procedure define_profile_get(p_path varchar2) is
    begin
        ords.define_handler(
            p_module_name => 'profile_lab',
            p_pattern     => p_path,
            p_method      => 'GET',
            p_source_type => ords.source_type_media,
            p_source      => q'~
                select 'application/json',
                       json_object(
                           'user_id' value user_id,
                           'display_name' value display_name,
                           'street_address' value street_address,
                           'postal_code' value postal_code
                           returning blob
                       )
                from lab_users
                where user_id = :id~'
        );
    end;
begin
    -- NONE disables ETag generation for this template
    ords.define_template(
        p_module_name => 'profile_lab',
        p_pattern     => 'users/:id/none',
        p_etag_type   => 'NONE'
    );
    define_profile_get('users/:id/none');

    -- Omit p_etag_type to use the ORDS default (HASH)
    ords.define_template(
        p_module_name => 'profile_lab',
        p_pattern     => 'users/:id/default'
    );
    define_profile_get('users/:id/default');
    commit;
end;
/
