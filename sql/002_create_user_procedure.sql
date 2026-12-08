-- Create a user or return the user ID from a previous request
create or replace procedure lab_create_user (
    p_client_id       in  lab_user_requests.client_id%type,
    p_idempotency_key in  lab_user_requests.idempotency_key%type,
    p_request_body    in  clob,
    p_user_id         out lab_users.user_id%type
) as
    l_profile       json_object_t;
    l_display_name  lab_users.display_name%type;
    l_address       lab_users.street_address%type;
    l_postal_code   lab_users.postal_code%type;

    function original_user_id return number is
        l_user_id       lab_users.user_id%type;
        l_original_body clob;
    begin
		-- Find the original POST for this OAuth2 client and idempotency key
        select user_id, request_body
          into l_user_id, l_original_body
          from lab_user_requests
         where client_id = p_client_id
           and idempotency_key = p_idempotency_key;

		-- Compare the JSON text exactly, including whitespaces. A different body cannot reuse this key
        if p_request_body is null or dbms_lob.compare(l_original_body, p_request_body) <> 0 then
            raise_application_error(-20001, 'Idempotency key already used with a different request body.');
        end if;

		-- A matching retry returns the user ID created by the original POST.
        return l_user_id;
    end original_user_id;
begin
    -- Handle a completed request before creating a profile
    if p_idempotency_key is not null then
        begin
            p_user_id := original_user_id(); -- Reuse the user ID from the original POST
            return;
        exception
            when no_data_found then
                null; -- First use of this key
        end;
    end if;

    l_profile := json_object_t.parse(p_request_body);

    l_display_name := l_profile.get_string('display_name');
    l_address      := l_profile.get_string('street_address');
    l_postal_code  := l_profile.get_string('postal_code');

    savepoint before_lab_create_user;
    insert into lab_users (display_name, street_address, postal_code)
    values (l_display_name, l_address, l_postal_code)
    returning user_id into p_user_id;

    if p_idempotency_key is null then
        return;
    end if;

    begin
        insert into lab_user_requests (client_id, idempotency_key, request_body, user_id)
        values (p_client_id, p_idempotency_key, p_request_body, p_user_id);
    exception
        when dup_val_on_index then
            -- Another session registered the key after our lookup
            rollback to before_lab_create_user;
            p_user_id := original_user_id();
        when others then
            rollback to before_lab_create_user;
            raise;
    end;
end;
/

select object_name, status
from user_objects
where object_type = 'PROCEDURE'
  and object_name = 'LAB_CREATE_USER';
