-- Use lab_users.profile_version to generate the ETag for the response for the requested profile
-- The client sends in the If-None-Match request header the ETag obtained from its previous GET
-- If the previous ETag matches the current ETag, ORDS returns 304 Not Modified with no response body
-- If it differs, ORDS returns the normal 200 OK response with the profile JSON and current ETag
begin
    ords.define_template(
        p_module_name => 'profile_lab',
        p_pattern     => 'users/:id',
        p_etag_type   => 'QUERY',
        p_etag_query  => 'select profile_version from lab_users where user_id = :id'
    );

    ords.define_handler(
        p_module_name => 'profile_lab',
        p_pattern     => 'users/:id',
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
    commit;
end;
/
