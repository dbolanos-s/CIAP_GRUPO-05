-- Actualización: el total del presupuesto pasa a ser un límite (y se agrega "reiniciar").
-- Supabase > SQL Editor > New query > pegar todo > Run

create or replace function public.configurar_presupuesto(p jsonb)
returns jsonb
language plpgsql
as $$
declare
  v_usuario   bigint;
  v_mes       char(7) := coalesce(nullif(p->>'mes', ''), to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM'));
  v_total     numeric := (p->>'total')::numeric;
  v_tot_act   numeric;
  v_asig      numeric;
  v_reparto   boolean := false;
  v_rechazado boolean := false;   -- el reparto pedido pasaba del total: no se guardó
  v_intentado numeric;            -- cuánto habría quedado repartido
  v_excedido  boolean := false;   -- lo repartido supera el total (p. ej. bajó el total)
  v_cat       smallint;
  a           jsonb;
begin
  insert into usuarios (telegram_user_id, nombre, username)
  values ((p->>'telegram_user_id')::bigint,
          coalesce(nullif(p->>'nombre', ''), 'Sin nombre'),
          nullif(p->>'username', ''))
  on conflict (telegram_user_id) do update
    set nombre = excluded.nombre, username = excluded.username
  returning usuario_id into v_usuario;

  -- 0) "reiniciar": borra el reparto del mes para empezar de cero
  if coalesce((p->>'reiniciar')::boolean, false) then
    delete from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
  end if;

  -- 1) total del mes ("Tengo $200 para este mes"). Es un LÍMITE: el bot nunca lo sube solo.
  if v_total is not null and v_total > 0 then
    insert into presupuesto_mes (usuario_id, mes, total) values (v_usuario, v_mes, v_total)
    on conflict (usuario_id, mes) do update set total = excluded.total, actualizado_en = now();
  end if;

  select total into v_tot_act from presupuesto_mes where usuario_id = v_usuario and mes = v_mes;

  -- 2) montos por categoría ("comida 10, transporte 5", "súmale 3 a transporte").
  --    Si con ellos lo repartido pasaría del total, NO se guarda ninguno (se deshace el bloque).
  if jsonb_array_length(coalesce(p->'asignaciones', '[]'::jsonb)) > 0 then
  begin
  for a in select * from jsonb_array_elements(coalesce(p->'asignaciones', '[]'::jsonb)) loop
    select categoria_id into v_cat from categorias where nombre = a->>'categoria';
    continue when v_cat is null or (a->>'monto') is null;
    if coalesce(a->>'operacion', 'fijar') = 'sumar' then
      -- "súmale 10 a transporte" (+10) o "quítale 5 a comida" (-5); nunca baja de 0
      update presupuesto_categoria
         set monto = greatest(0, monto + (a->>'monto')::numeric), actualizado_en = now()
       where usuario_id = v_usuario and mes = v_mes and categoria_id = v_cat;
      if not found then
        insert into presupuesto_categoria (usuario_id, mes, categoria_id, monto)
        values (v_usuario, v_mes, v_cat, greatest(0, (a->>'monto')::numeric));
      end if;
    else
      insert into presupuesto_categoria (usuario_id, mes, categoria_id, monto)
      values (v_usuario, v_mes, v_cat, greatest(0, (a->>'monto')::numeric))
      on conflict (usuario_id, mes, categoria_id) do update
        set monto = excluded.monto, actualizado_en = now();
    end if;
  end loop;

  select coalesce(sum(monto), 0) into v_intentado
  from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
  if v_tot_act is not null and v_intentado > v_tot_act + 0.004 then
    raise exception 'excede_presupuesto';     -- deshace solo este bloque
  end if;
  exception when raise_exception then
    v_rechazado := true;
  end;
  end if;

  -- 3) "sugerido": reparte lo que falta entre las categorías sin monto
  if coalesce((p->>'sugerido')::boolean, false) then
    select total into v_tot_act from presupuesto_mes where usuario_id = v_usuario and mes = v_mes;
    select coalesce(sum(monto), 0) into v_asig from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
    if v_tot_act is not null and v_tot_act > v_asig then
      insert into presupuesto_categoria (usuario_id, mes, categoria_id, monto)
      select v_usuario, v_mes, c.categoria_id,
             round((v_tot_act - v_asig) * c.presupuesto_mensual / sum(c.presupuesto_mensual) over (), 2)
      from categorias c
      where c.presupuesto_mensual > 0
        and not exists (select 1 from presupuesto_categoria x
                        where x.usuario_id = v_usuario and x.mes = v_mes and x.categoria_id = c.categoria_id);
    end if;
  end if;

  -- 4) solo si NUNCA dio un total, el total pasa a ser lo que repartió
  select coalesce(sum(monto), 0) into v_asig from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
  select total into v_tot_act from presupuesto_mes where usuario_id = v_usuario and mes = v_mes;
  if v_asig > 0 and v_tot_act is null then
    insert into presupuesto_mes (usuario_id, mes, total) values (v_usuario, v_mes, v_asig);
    v_tot_act := v_asig;
  end if;
  v_excedido := v_tot_act is not null and v_asig > v_tot_act + 0.004;   -- p. ej. bajó el total

  -- 5) ¿sigue la conversación de reparto? (falta repartir, se pasó o se rechazó, y no dijo "listo")
  v_reparto := coalesce((p->>'continuar')::boolean, true)
               and not coalesce((p->>'terminar')::boolean, false)
               and v_tot_act is not null
               and (v_asig < v_tot_act - 0.004 or v_excedido or v_rechazado);
  update usuarios
     set estado       = case when v_reparto then 'repartiendo_presupuesto' end,
         estado_hasta = case when v_reparto then now() + interval '30 minutes' end
   where usuario_id = v_usuario;

  return public.resumen_presupuesto(v_usuario, v_mes)
         || jsonb_build_object('en_reparto', v_reparto, 'rechazado', v_rechazado,
                               'intentado', v_intentado, 'excedido', v_excedido);
end;
$$;
notify pgrst, 'reload schema';
