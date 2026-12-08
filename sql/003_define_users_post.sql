declare
    c_module constant varchar2(30) := 'profile_lab';
    l_count number;
begin
    -- Preserve other templates when this script is run again
    select count(*) into l_count from user_ords_modules where name = c_module;
    if l_count = 0 then
        ords.define_module(p_module_name => c_module, p_base_path => '/profile-lab/');
    end if;

    ords.define_template(p_module_name => c_module, p_pattern => 'users',
                         p_etag_type => 'NONE');

    ords.define_handler(
        p_module_name    => c_module,
        p_pattern        => 'users',
        p_method         => 'POST',
        p_source_type    => ords.source_type_plsql,
        p_mimes_allowed  => 'application/json',
        p_source         => q'~
declare
    l_user_id number;
    e_key_reused exception;
    pragma exception_init(e_key_reused, -20001);
begin
    if :current_user is null then
        :status_code := 401;
        return;
    end if;

    lab_create_user(
        p_client_id       => :current_user,
        p_idempotency_key => :idempotency_key,
        p_request_body    => :body_text,
        p_user_id         => l_user_id
    );

    :status_code := 201;
    owa_util.mime_header('application/json', true);
    htp.prn(json_object('user_id' value l_user_id));
exception
    when e_key_reused then
        :status_code := 422;
        owa_util.mime_header('application/json', true);
        htp.prn('{"error":"Idempotency key already used with a different request body."}');
end;~'
    );

    ords.define_parameter(
        p_module_name        => c_module,
        p_pattern            => 'users',
        p_method             => 'POST',
        p_name               => 'Idempotency-Key',
        p_bind_variable_name => 'idempotency_key',
        p_source_type        => 'HEADER',
        p_param_type         => 'STRING',
        p_access_method      => 'IN'
    );
    commit;
end;
/

select h.method, t.uri_template, p.name as header_name, p.bind_variable_name
from user_ords_modules m
join user_ords_templates t on t.module_id = m.id
join user_ords_handlers h on h.template_id = t.id
join user_ords_parameters p on p.handler_id = h.id
where m.name = 'profile_lab'
  and t.uri_template = 'users'
  and h.method = 'POST'
  and p.name = 'Idempotency-Key';
