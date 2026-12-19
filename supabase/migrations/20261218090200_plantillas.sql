-- Plantillas con las que arranca el estudio (las mismas que el modo demostración).
-- Se generan desde lib/data/plantillas_base.dart.

insert into public.plantillas (nombre, categoria, descripcion, cuerpo) values
('Apersonamiento con domicilio procesal y casilla electrónica', 'Escritos judiciales', 'Para apersonarse a cualquier juzgado o sala, señalar domicilio procesal y casilla SINOE.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Me apersono al proceso y señalo domicilio procesal y casilla electrónica**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

{{cliente.generales}}, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

**I. APERSONAMIENTO**
Que, habiendo tomado conocimiento del presente proceso, me apersono a la instancia en calidad de {{calidad_procesal}}, a fin de ejercer mi derecho de defensa conforme a ley.

**II. DOMICILIO PROCESAL Y CASILLA ELECTRÓNICA**
Señalo como domicilio procesal {{estudio.domicilio_procesal}}, y como casilla electrónica la N° {{abogado.casilla}} del Sistema de Notificaciones Electrónicas (SINOE) del Poder Judicial, conforme a la Ley N° 30229, donde se me hará llegar las notificaciones que correspondan.

**III. DELEGACIÓN DE FACULTADES**
Otorgo al letrado que autoriza el presente escrito, {{abogado.nombre}}, las facultades generales de representación a que se refiere el artículo 74 del Código Procesal Civil, conforme al artículo 80 del mismo cuerpo legal, declarando estar instruido(a) de sus alcances y señalando como mi domicilio personal el indicado en mis generales.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.

**ANEXOS:**
- 1-A Copia de mi documento de identidad.
- 1-B Constancia de habilitación del abogado.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Variación de domicilio procesal y casilla electrónica', 'Escritos judiciales', 'Comunica un nuevo domicilio procesal o una nueva casilla SINOE.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Vario domicilio procesal y casilla electrónica**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, a partir de la fecha, **VARÍO** mi domicilio procesal y casilla electrónica, señalando como nuevo domicilio procesal {{estudio.domicilio_procesal}} y como casilla electrónica la N° {{abogado.casilla}} del SINOE, solicitando que en lo sucesivo se me notifique en ellos.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Delegación de facultades de representación al abogado', 'Escritos judiciales', 'Otorga al abogado las facultades generales del artículo 74 del CPC.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Delego facultades de representación**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, de conformidad con el artículo 80 del Código Procesal Civil, **OTORGO** al abogado {{abogado.nombre}}, con registro {{abogado.colegiatura}}, las facultades generales de representación a que se refiere el artículo 74 del citado código, declarando estar instruido(a) de la representación que otorgo y de sus alcances.

Señalo como mi domicilio personal el ubicado en {{cliente.domicilio}}.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Demanda de obligación de dar suma de dinero', 'Escritos judiciales', 'Cobro de una deuda dineraria con intereses, costas y costos.',
'>>**Sumilla: Interpongo demanda de obligación de dar suma de dinero**

**SEÑOR JUEZ ESPECIALIZADO EN LO CIVIL DE {{distrito_judicial}}:**

{{cliente.generales}}, señalando domicilio procesal en {{estudio.domicilio_procesal}} y casilla electrónica N° {{abogado.casilla}}; a usted respetuosamente digo:

**I. DEMANDADO**
Interpongo demanda contra **{{demandado_nombre}}**, identificado con DNI N° {{demandado_dni:dni}}, a quien se le notificará en {{demandado_domicilio}}.

**II. PETITORIO**
Solicito que el demandado cumpla con pagarme la suma de **S/ {{monto:moneda}} ({{monto:letras}})**, más los intereses legales devengados desde la fecha de vencimiento de la obligación, con expresa condena de costas y costos del proceso.

**III. FUNDAMENTOS DE HECHO**
{{fundamentos_de_hecho:parrafo}}

**IV. FUNDAMENTACIÓN JURÍDICA**
- Artículo 1219 del Código Civil: derecho del acreedor a emplear las medidas legales para que el deudor le procure aquello a que está obligado.
- Artículo 1324 del Código Civil: las obligaciones de dar sumas de dinero devengan el interés legal desde que el deudor incurre en mora.
- Artículos 424 y 425 del Código Procesal Civil: requisitos y anexos de la demanda.

**V. VÍA PROCEDIMENTAL**
La presente demanda se tramita en la vía del {{vía_procedimental}}.

**VI. MONTO DEL PETITORIO**
S/ {{monto:moneda}}.

**VII. MEDIOS PROBATORIOS**
{{medios_probatorios:parrafo}}

**VIII. ANEXOS**
- 1-A Copia de mi documento de identidad.
- 1-B Documentos que acreditan la obligación.
- 1-C Acta de conciliación extrajudicial.
- 1-D Arancel judicial por ofrecimiento de pruebas y cédulas de notificación.

**POR LO EXPUESTO:**
A usted, señor Juez, pido admitir la demanda y, en su oportunidad, declararla fundada.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Contestación de demanda', 'Escritos judiciales', 'Contesta la demanda negando o reconociendo los hechos y ofreciendo pruebas.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Contesto la demanda**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

{{cliente.generales}}, con domicilio procesal en {{estudio.domicilio_procesal}} y casilla electrónica N° {{abogado.casilla}}, en el proceso seguido por {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, habiendo sido notificado(a) con la demanda y sus anexos el {{fecha_de_notificación:fecha}}, dentro del plazo de ley y conforme al artículo 442 del Código Procesal Civil, **CONTESTO LA DEMANDA**, solicitando que en su oportunidad sea declarada **INFUNDADA**, por los fundamentos que paso a exponer:

**I. PRONUNCIAMIENTO SOBRE LOS HECHOS DE LA DEMANDA**
{{pronunciamiento_sobre_los_hechos:parrafo}}

**II. FUNDAMENTOS DE HECHO DE LA CONTESTACIÓN**
{{fundamentos_de_hecho:parrafo}}

**III. FUNDAMENTOS DE DERECHO**
{{fundamentos_de_derecho:parrafo}}

**IV. MEDIOS PROBATORIOS**
{{medios_probatorios:parrafo}}

**V. ANEXOS**
- 1-A Copia de mi documento de identidad.
- 1-B Documentales ofrecidas como medios probatorios.
- 1-C Tasa judicial por ofrecimiento de pruebas.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Absuelvo traslado', 'Escritos judiciales', 'Absuelve el traslado de un escrito, excepción o pedido de la otra parte.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Absuelvo traslado**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, habiendo sido notificado(a) con la Resolución N° {{resolución_n}}, que corre traslado de {{escrito_de_la_otra_parte}}, dentro del plazo concedido **ABSUELVO EL TRASLADO** en los siguientes términos:

{{fundamentos:parrafo}}

Por estas consideraciones, solicito que lo pedido por la contraparte sea desestimado.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Solicito reprogramación de audiencia', 'Escritos judiciales', 'Pide nueva fecha de audiencia por cruce de diligencias u otra causa justificada.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Solicito reprogramación de audiencia**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, mediante Resolución N° {{resolución_n}}, se ha programado la audiencia {{tipo_de_audiencia}} para el día {{fecha_de_audiencia:fecha}} a las {{hora_de_audiencia}} horas.

Sin embargo, {{motivo_de_la_reprogramación:parrafo}}

Por ello, y a fin de no afectar el derecho de defensa, **SOLICITO** se reprograme la citada audiencia para una nueva fecha, lo que acredito con los documentos que adjunto.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.

**ANEXOS:**
- 1-A Documento que acredita el motivo de la reprogramación.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Recurso de apelación', 'Escritos judiciales', 'Apela una resolución precisando el error y el agravio (art. 366 CPC).',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Interpongo recurso de apelación**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, habiendo sido notificado(a) el {{fecha_de_notificación:fecha}} con la Resolución N° {{resolución_n}}, que {{lo_que_resuelve}}, y al no encontrarla arreglada a derecho, dentro del plazo de ley interpongo **RECURSO DE APELACIÓN**, a fin de que el superior jerárquico la **REVOQUE** {{pretensión_impugnatoria}}, conforme a los artículos 364 y siguientes del Código Procesal Civil.

**I. ERRORES DE HECHO Y DE DERECHO**
{{errores_de_la_resolución:parrafo}}

**II. NATURALEZA DEL AGRAVIO**
{{agravio:parrafo}}

**III. FUNDAMENTACIÓN DEL RECURSO**
{{fundamentos:parrafo}}

**POR LO EXPUESTO:**
A usted, señor Juez, pido conceder el recurso y elevar los actuados al superior.

**ANEXOS:**
- 1-A Tasa judicial por apelación.
- 1-B Cédulas de notificación.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Solicito copias certificadas', 'Escritos judiciales', 'Pide copias certificadas de piezas del expediente.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Solicito copias certificadas**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, para los fines que estime pertinentes, **SOLICITO** se expida a mi favor copias certificadas de las siguientes piezas procesales:
{{piezas_solicitadas:parrafo}}

Para tal efecto, adjunto el arancel judicial correspondiente.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.

**ANEXOS:**
- 1-A Arancel judicial por copias certificadas.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Solicito se expida resolución (impulso procesal)', 'Escritos judiciales', 'Pide que el juzgado provea un escrito o emita la resolución pendiente.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Solicito se emita pronunciamiento**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, con fecha {{fecha_del_escrito_pendiente:fecha}} presenté el escrito mediante el cual {{lo_que_se_pidió}}, sin que a la fecha haya merecido pronunciamiento.

En atención al principio de celeridad procesal y al deber del juez de impulsar el proceso, **SOLICITO** se sirva emitir la resolución que corresponda.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Medida cautelar de embargo en forma de retención', 'Escritos judiciales', 'Solicitud de embargo sobre cuentas o créditos del obligado (art. 657 CPC).',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Cautelar
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Solicito medida cautelar de embargo en forma de retención**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

**I. PETITORIO**
Solicito se trabe **MEDIDA CAUTELAR DE EMBARGO EN FORMA DE RETENCIÓN** sobre las cuentas, depósitos y valores que el demandado {{expediente.contraparte}} mantenga en {{entidades_financieras}}, hasta por la suma de **S/ {{monto:moneda}} ({{monto:letras}})**, conforme a los artículos 642 y 657 del Código Procesal Civil.

**II. VEROSIMILITUD DEL DERECHO**
{{verosimilitud_del_derecho:parrafo}}

**III. PELIGRO EN LA DEMORA**
{{peligro_en_la_demora:parrafo}}

**IV. RAZONABILIDAD DE LA MEDIDA**
La medida solicitada se limita al monto adeudado y resulta adecuada para asegurar la eficacia de la decisión final.

**V. CONTRACAUTELA**
Ofrezco contracautela de naturaleza {{contracautela}}.

**ANEXOS:**
- 1-A Copia de la demanda y sus anexos.
- 1-B Arancel judicial por medida cautelar.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Desistimiento del proceso', 'Escritos judiciales', 'Desistimiento del proceso o de la pretensión, con firma legalizada.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Me desisto {{del_proceso_o_de_la_pretensión}}**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

Que, por convenir a mis intereses y al amparo de los artículos 340 y siguientes del Código Procesal Civil, me **DESISTO {{del_proceso_o_de_la_pretensión}}**, solicitando se tenga por concluido el presente proceso, para lo cual legalizo mi firma ante el auxiliar jurisdiccional.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Escrito libre', 'Escritos judiciales', 'Estructura básica de escrito con sumilla, para cualquier pedido.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: {{sumilla}}**
**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

**{{cliente.nombre}}**, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; a usted respetuosamente digo:

{{contenido:parrafo}}
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Demanda de alimentos', 'Familia', 'Pensión de alimentos para hijo o hija menor ante el Juzgado de Paz Letrado.',
'>>**Sumilla: Interpongo demanda de alimentos**

**SEÑOR JUEZ DEL JUZGADO DE PAZ LETRADO DE {{distrito}}:**

{{cliente.generales}}, en representación de mi menor hijo(a) **{{nombre_del_menor}}**, de {{edad_del_menor}} años de edad, señalando domicilio procesal en {{estudio.domicilio_procesal}} y casilla electrónica N° {{abogado.casilla}}; a usted respetuosamente digo:

**I. DEMANDADO**
Interpongo demanda de alimentos contra **{{demandado_nombre}}**, identificado con DNI N° {{demandado_dni:dni}}, a quien se le notificará en {{demandado_domicilio}}.

**II. PETITORIO**
Solicito que el demandado acuda a favor de nuestro(a) menor hijo(a) con una pensión alimenticia mensual y adelantada de **S/ {{pensión:moneda}} ({{pensión:letras}})**, o el equivalente al {{porcentaje}} % de sus ingresos.

**III. FUNDAMENTOS DE HECHO**
{{fundamentos_de_hecho:parrafo}}

**IV. NECESIDADES DEL MENOR Y CAPACIDAD DEL OBLIGADO**
{{necesidades_y_capacidad:parrafo}}

**V. FUNDAMENTACIÓN JURÍDICA**
- Artículo 472 del Código Civil: noción de alimentos.
- Artículo 481 del Código Civil: los alimentos se regulan según las necesidades de quien los pide y las posibilidades de quien debe darlos.

**VI. MEDIOS PROBATORIOS**
- Partida de nacimiento del menor.
- Boletas y comprobantes de gastos de alimentación, salud y educación.
{{otros_medios_probatorios:parrafo}}

**VII. ANEXOS**
- 1-A Copia de mi documento de identidad.
- 1-B Partida de nacimiento del menor.
- 1-C Comprobantes de gastos.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Demanda de desalojo por ocupación precaria', 'Escritos judiciales', 'Restitución de un inmueble ocupado sin título o con título fenecido (art. 911 CC).',
'>>**Sumilla: Interpongo demanda de desalojo por ocupación precaria**

**SEÑOR JUEZ ESPECIALIZADO EN LO CIVIL DE {{distrito_judicial}}:**

{{cliente.generales}}, señalando domicilio procesal en {{estudio.domicilio_procesal}} y casilla electrónica N° {{abogado.casilla}}; a usted respetuosamente digo:

**I. DEMANDADO**
Interpongo demanda contra **{{demandado_nombre}}**, identificado con DNI N° {{demandado_dni:dni}}, a quien se notificará en el inmueble materia de la demanda.

**II. PETITORIO**
Solicito que el demandado desocupe y me restituya el inmueble ubicado en **{{dirección_del_inmueble}}**, inscrito en la Partida Electrónica N° {{partida_electrónica}} del Registro de Predios de {{zona_registral}}, por ocupación precaria, con costas y costos.

**III. FUNDAMENTOS DE HECHO**
{{fundamentos_de_hecho:parrafo}}

**IV. FUNDAMENTACIÓN JURÍDICA**
- Artículo 911 del Código Civil: la posesión precaria es la que se ejerce sin título alguno o cuando el que se tenía ha fenecido.
- Artículo 923 del Código Civil: atributos de la propiedad.

**V. VÍA PROCEDIMENTAL**
Proceso sumarísimo.

**VI. MEDIOS PROBATORIOS**
- Copia literal de la Partida Electrónica N° {{partida_electrónica}}.
- Carta notarial de requerimiento de devolución.
{{otros_medios_probatorios:parrafo}}

**VII. ANEXOS**
- 1-A Copia de mi documento de identidad.
- 1-B Copia literal de dominio.
- 1-C Carta notarial.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Demanda laboral de pago de beneficios sociales', 'Laboral', 'CTS, gratificaciones y vacaciones impagas, con la Nueva Ley Procesal del Trabajo.',
'>>**Sumilla: Interpongo demanda de pago de beneficios sociales**

**SEÑOR JUEZ DEL JUZGADO ESPECIALIZADO DE TRABAJO DE {{distrito_judicial}}:**

{{cliente.generales}}, señalando domicilio procesal en {{estudio.domicilio_procesal}} y casilla electrónica N° {{abogado.casilla}}; a usted respetuosamente digo:

**I. DEMANDADA**
Interpongo demanda contra **{{empleador_razon_social}}**, con RUC N° {{empleador_ruc:ruc}}, con domicilio en {{empleador_domicilio}}.

**II. PETITORIO**
Solicito el pago de **S/ {{monto_total:moneda}} ({{monto_total:letras}})** por los siguientes conceptos, más intereses legales, costas y costos:
- Compensación por tiempo de servicios: S/ {{cts:moneda}}.
- Gratificaciones legales: S/ {{gratificaciones:moneda}}.
- Vacaciones no gozadas y truncas: S/ {{vacaciones:moneda}}.

**III. DATOS DE LA RELACIÓN LABORAL**
- Fecha de ingreso: {{fecha_de_ingreso:fecha}}.
- Fecha de cese: {{fecha_de_cese:fecha}}.
- Cargo: {{cargo}}.
- Última remuneración: S/ {{remuneración:moneda}}.

**IV. FUNDAMENTOS DE HECHO**
{{fundamentos_de_hecho:parrafo}}

**V. FUNDAMENTACIÓN JURÍDICA**
- Ley N° 29497, Nueva Ley Procesal del Trabajo.
- Decreto Supremo N° 001-97-TR, TUO de la Ley de Compensación por Tiempo de Servicios.
- Ley N° 27735, que regula las gratificaciones.
- Decreto Legislativo N° 713, sobre descansos remunerados.

**VI. MEDIOS PROBATORIOS**
- Boletas de pago.
- Contrato de trabajo o constancia de labores.
- Liquidación de beneficios sociales.

**VII. ANEXOS**
- 1-A Copia de mi documento de identidad.
- 1-B Boletas de pago y documentos de la relación laboral.
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Denuncia penal ante la Fiscalía', 'Penal', 'Denuncia de parte ante la Fiscalía Provincial Penal.',
'>>**Sumilla: Formulo denuncia penal**

**SEÑOR FISCAL DE LA FISCALÍA PROVINCIAL PENAL DE {{distrito_fiscal}}:**

{{cliente.generales}}, señalando domicilio procesal en {{estudio.domicilio_procesal}}; a usted respetuosamente digo:

Que, al amparo del artículo 159 de la Constitución Política del Perú y del Código Procesal Penal, **FORMULO DENUNCIA PENAL** contra **{{denunciado_nombre}}**, identificado con DNI N° {{denunciado_dni:dni}}, con domicilio en {{denunciado_domicilio}}, por la presunta comisión del delito de **{{delito}}**, en agravio de {{agraviado}}, por los fundamentos siguientes:

**I. HECHOS**
{{hechos:parrafo}}

**II. CALIFICACIÓN JURÍDICA**
{{calificación_jurídica:parrafo}}

**III. ELEMENTOS DE CONVICCIÓN**
{{elementos_de_convicción:parrafo}}

**POR LO EXPUESTO:**
A usted, señor Fiscal, pido tener por formulada la denuncia, abrir investigación y realizar las diligencias que correspondan.

**ANEXOS:**
- 1-A Copia de mi documento de identidad.
- 1-B Documentos que sustentan la denuncia.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Constitución en actor civil', 'Penal', 'Solicitud del agraviado para constituirse en actor civil antes de concluir la investigación preparatoria.',
'>>Expediente: {{expediente.numero}}
>>Especialista: {{expediente.especialista}}
>>Cuaderno: Principal
>>Escrito N°: {{escrito_n}}
>>**Sumilla: Solicito constitución en actor civil**

**SEÑOR JUEZ DEL {{expediente.juzgado}}:**

{{cliente.generales}}, en la investigación seguida contra {{expediente.contraparte}} por el delito de {{delito}}; a usted respetuosamente digo:

Que, en mi condición de agraviado(a), y de conformidad con los artículos 98 y siguientes del Código Procesal Penal, **SOLICITO** se me constituya en **ACTOR CIVIL**, por los siguientes fundamentos:

**I. HECHOS**
{{hechos:parrafo}}

**II. DAÑO SUFRIDO Y PRETENSIÓN RESARCITORIA**
{{daño_y_pretensión:parrafo}}
Estimo la reparación civil en **S/ {{reparación_civil:moneda}} ({{reparación_civil:letras}})**.

**III. PRUEBAS**
{{pruebas:parrafo}}
**POR LO EXPUESTO:**
A usted, señor Juez, pido acceder a lo solicitado por ser de ley.

**ANEXOS:**
- 1-A Copia de mi documento de identidad.
- 1-B Documentos que acreditan el daño.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de compraventa de inmueble', 'Minutas notariales', 'Compraventa de inmueble inscrito, con precio cancelado o por pagar.',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **COMPRAVENTA** que celebran, de una parte, **{{vendedor_nombre}}**, identificado(a) con DNI N° {{vendedor_dni:dni}}, de estado civil {{vendedor_estado_civil}}, de ocupación {{vendedor_ocupacion}}, con domicilio en {{vendedor_domicilio}}, a quien en adelante se denominará **EL VENDEDOR**; y, de la otra parte, **{{comprador_nombre}}**, identificado(a) con DNI N° {{comprador_dni:dni}}, de estado civil {{comprador_estado_civil}}, de ocupación {{comprador_ocupacion}}, con domicilio en {{comprador_domicilio}}, a quien en adelante se denominará **EL COMPRADOR**; en los términos y condiciones siguientes:

**PRIMERA.- ANTECEDENTES.** EL VENDEDOR es propietario del inmueble ubicado en **{{dirección_del_inmueble}}**, con un área de {{área}} m², cuyos linderos y medidas perimétricas corren inscritos en la Partida Electrónica N° {{partida_electrónica}} del Registro de Predios de {{zona_registral}}.

**SEGUNDA.- OBJETO.** Por el presente contrato, EL VENDEDOR transfiere en venta real y enajenación perpetua a favor de EL COMPRADOR el inmueble descrito en la cláusula anterior, incluyendo sus aires, usos, costumbres, servidumbres y todo cuanto de hecho y por derecho le corresponde, sin reserva ni limitación alguna, de conformidad con el artículo 1529 del Código Civil.

**TERCERA.- PRECIO Y FORMA DE PAGO.** El precio pactado es de **S/ {{precio:moneda}} ({{precio:letras}})**, que EL COMPRADOR paga de la siguiente forma: {{forma_de_pago:parrafo}}

**CUARTA.- JUSTIPRECIO.** Las partes declaran que entre el precio pactado y el valor del inmueble existe la más justa y perfecta equivalencia y que, si hubiera alguna diferencia, se hacen mutua donación de ella, renunciando a cualquier acción que pudiera invalidar el presente contrato.

**QUINTA.- SANEAMIENTO.** EL VENDEDOR declara que sobre el inmueble no pesa carga, gravamen, embargo ni medida judicial o extrajudicial que limite su libre disposición y se obliga al saneamiento por evicción, vicios ocultos y hecho propio conforme a ley.

**SEXTA.- ENTREGA.** La entrega del inmueble se realiza {{momento_de_entrega}}.

**SÉTIMA.- TRIBUTOS.** El impuesto predial y los arbitrios hasta la fecha de la escritura son de cargo de EL VENDEDOR; el impuesto de alcabala, de EL COMPRADOR.

**OCTAVA.- GASTOS.** Los gastos notariales y registrales son de cargo de {{cargo_de_los_gastos}}.

**NOVENA.- DOMICILIO Y JURISDICCIÓN.** Las partes señalan como sus domicilios los indicados en la introducción y se someten a la competencia de los jueces de {{estudio.ciudad}}.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de constitución de S.A.C.', 'Minutas notariales', 'Pacto social y estatuto básico de una sociedad anónima cerrada (Ley 26887).',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **CONSTITUCIÓN DE SOCIEDAD ANÓNIMA CERRADA** que otorgan:
- **{{socio_1_nombre}}**, identificado(a) con DNI N° {{socio_1_dni:dni}}, de estado civil {{socio_1_estado_civil}}, de ocupación {{socio_1_ocupacion}}, con domicilio en {{socio_1_domicilio}}.
- **{{socio_2_nombre}}**, identificado(a) con DNI N° {{socio_2_dni:dni}}, de estado civil {{socio_2_estado_civil}}, de ocupación {{socio_2_ocupacion}}, con domicilio en {{socio_2_domicilio}}.

En los términos siguientes:

**PRIMERO.- PACTO SOCIAL.** Por el presente, los otorgantes constituyen una sociedad anónima cerrada bajo la denominación **{{denominación_social}} S.A.C.**, con domicilio en {{domicilio_social}}, que se rige por el estatuto que sigue y por la Ley N° 26887, Ley General de Sociedades.

**SEGUNDO.- CAPITAL.** El capital social es de **S/ {{capital:moneda}} ({{capital:letras}})**, representado por {{número_de_acciones}} acciones nominativas de S/ {{valor_nominal:moneda}} cada una, íntegramente suscritas y pagadas en {{forma_de_aporte}}, de la siguiente manera:
{{suscripción_de_acciones:parrafo}}

**TERCERO.- ESTATUTO.**
**Artículo 1.- Objeto.** La sociedad tiene por objeto {{objeto_social:parrafo}}
**Artículo 2.- Duración.** La duración de la sociedad es indeterminada; inicia sus operaciones en la fecha de este pacto.
**Artículo 3.- Órganos.** Son órganos de la sociedad la junta general de accionistas y la gerencia. La sociedad no tendrá directorio.
**Artículo 4.- Gerencia.** El gerente general tiene las facultades de representación, administración y gestión que le confiere la ley y las que le otorgue la junta.

**CUARTO.- NOMBRAMIENTO.** Se designa como gerente general a **{{gerente_nombre}}**, identificado(a) con DNI N° {{gerente_dni:dni}}.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de constitución de E.I.R.L.', 'Minutas notariales', 'Empresa individual de responsabilidad limitada (Decreto Ley 21621).',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **CONSTITUCIÓN DE EMPRESA INDIVIDUAL DE RESPONSABILIDAD LIMITADA** que otorga **{{titular_nombre}}**, identificado(a) con DNI N° {{titular_dni:dni}}, de estado civil {{titular_estado_civil}}, de ocupación {{titular_ocupacion}}, con domicilio en {{titular_domicilio}}, en los términos siguientes:

**PRIMERO.-** El otorgante constituye una empresa individual de responsabilidad limitada denominada **{{denominación}} E.I.R.L.**, con domicilio en {{domicilio_de_la_empresa}}, que se rige por el Decreto Ley N° 21621 y por el estatuto siguiente.

**SEGUNDO.- OBJETO.** La empresa tiene por objeto {{objeto:parrafo}}

**TERCERO.- CAPITAL.** El capital es de **S/ {{capital:moneda}} ({{capital:letras}})**, aportado íntegramente por el titular en {{forma_de_aporte}}.

**CUARTO.- ÓRGANOS.** Son órganos de la empresa el titular y la gerencia. Se designa como gerente a **{{gerente_nombre}}**, identificado(a) con DNI N° {{gerente_dni:dni}}, con las facultades que la ley le confiere.

**QUINTO.- DURACIÓN.** La duración de la empresa es indeterminada.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de donación de inmueble', 'Minutas notariales', 'Donación de inmueble, que debe constar en escritura pública (art. 1625 CC).',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **DONACIÓN** que otorga **{{donante_nombre}}**, identificado(a) con DNI N° {{donante_dni:dni}}, de estado civil {{donante_estado_civil}}, con domicilio en {{donante_domicilio}}, en adelante **EL DONANTE**, a favor de **{{donatario_nombre}}**, identificado(a) con DNI N° {{donatario_dni:dni}}, de estado civil {{donatario_estado_civil}}, con domicilio en {{donatario_domicilio}}, en adelante **EL DONATARIO**, en los términos siguientes:

**PRIMERA.-** EL DONANTE es propietario del inmueble ubicado en **{{dirección_del_inmueble}}**, inscrito en la Partida Electrónica N° {{partida_electrónica}} del Registro de Predios de {{zona_registral}}.

**SEGUNDA.-** Por el presente contrato y de conformidad con los artículos 1621 y 1625 del Código Civil, EL DONANTE dona a título gratuito a favor de EL DONATARIO el inmueble descrito, cuyo valor se estima en **S/ {{valor:moneda}} ({{valor:letras}})**.

**TERCERA.-** EL DONATARIO acepta la donación y agradece la liberalidad.

**CUARTA.-** EL DONANTE declara que el inmueble se encuentra libre de cargas y gravámenes y que la presente donación no excede de lo que puede disponer conforme a ley.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de anticipo de legítima', 'Minutas notariales', 'Transferencia gratuita a un heredero forzoso como adelanto de herencia (art. 831 CC).',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **ANTICIPO DE LEGÍTIMA** que otorga **{{otorgante_nombre}}**, identificado(a) con DNI N° {{otorgante_dni:dni}}, de estado civil {{otorgante_estado_civil}}, con domicilio en {{otorgante_domicilio}}, a favor de su {{parentesco}} **{{beneficiario_nombre}}**, identificado(a) con DNI N° {{beneficiario_dni:dni}}, con domicilio en {{beneficiario_domicilio}}, en los términos siguientes:

**PRIMERA.-** EL OTORGANTE es propietario del inmueble ubicado en **{{dirección_del_inmueble}}**, inscrito en la Partida Electrónica N° {{partida_electrónica}} del Registro de Predios de {{zona_registral}}.

**SEGUNDA.-** Por el presente, EL OTORGANTE transfiere a título de anticipo de legítima, conforme al artículo 831 del Código Civil, el inmueble descrito a favor de EL BENEFICIARIO, su heredero forzoso, valorizado en **S/ {{valor:moneda}} ({{valor:letras}})**.

**TERCERA.-** EL BENEFICIARIO acepta el anticipo, que será considerado a cuenta de su legítima al momento de la partición.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de otorgamiento de poder', 'Minutas notariales', 'Poder por escritura pública con facultades generales y especiales (art. 156 CC).',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **OTORGAMIENTO DE PODER** que otorga **{{poderdante_nombre}}**, identificado(a) con DNI N° {{poderdante_dni:dni}}, de estado civil {{poderdante_estado_civil}}, con domicilio en {{poderdante_domicilio}}, a quien se denominará **EL PODERDANTE**, a favor de **{{apoderado_nombre}}**, identificado(a) con DNI N° {{apoderado_dni:dni}}, con domicilio en {{apoderado_domicilio}}, a quien se denominará **EL APODERADO**, en los términos siguientes:

**PRIMERA.-** EL PODERDANTE otorga poder amplio y suficiente a favor de EL APODERADO para que, en su nombre y representación, pueda: {{facultades:parrafo}}

**SEGUNDA.-** Para los actos de disposición o gravamen de bienes, EL APODERADO queda expresamente facultado conforme al artículo 156 del Código Civil respecto de: {{actos_de_disposición}}.

**TERCERA.-** El presente poder tiene una vigencia de {{vigencia}}.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Minuta de mutuo dinerario', 'Minutas notariales', 'Préstamo de dinero con plazo, intereses y garantía (art. 1648 CC).',
'^^**MINUTA DE {{título_de_la_minuta}}**

**SEÑOR NOTARIO:**

Sírvase usted extender en su Registro de Escrituras Públicas una de **MUTUO DINERARIO** que celebran, de una parte, **{{mutuante_nombre}}**, identificado(a) con DNI N° {{mutuante_dni:dni}}, con domicilio en {{mutuante_domicilio}}, a quien se denominará **EL MUTUANTE**; y, de la otra, **{{mutuatario_nombre}}**, identificado(a) con DNI N° {{mutuatario_dni:dni}}, con domicilio en {{mutuatario_domicilio}}, a quien se denominará **EL MUTUATARIO**; en los términos siguientes:

**PRIMERA.-** Por el presente contrato, conforme al artículo 1648 del Código Civil, EL MUTUANTE entrega en préstamo a EL MUTUATARIO la suma de **S/ {{monto:moneda}} ({{monto:letras}})**, que este declara recibir a su entera satisfacción mediante {{medio_de_pago}}.

**SEGUNDA.-** EL MUTUATARIO se obliga a devolver la suma prestada en un plazo de {{plazo}}, de la siguiente forma: {{cronograma:parrafo}}

**TERCERA.-** El préstamo devengará un interés compensatorio de {{tasa_de_interés}} % anual. En caso de incumplimiento se aplicará el interés moratorio legal.

**CUARTA.-** El incumplimiento de dos cuotas consecutivas dará derecho a EL MUTUANTE a dar por vencidos todos los plazos y exigir el pago total de lo adeudado.
Agregue usted, señor Notario, lo que fuere de ley, haga los insertos que correspondan y eleve la presente minuta a escritura pública, cursando los partes respectivos a la Superintendencia Nacional de los Registros Públicos para su inscripción.

>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^Autoriza la minuta: **{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Solicitud de sucesión intestada notarial', 'Notarial no contencioso', 'Declaración de herederos ante notario (Ley 26662).',
'>>**Sumilla: Solicito sucesión intestada**

**SEÑOR NOTARIO DE {{ciudad_de_la_notaría}}, DR(A). {{notario}}:**

{{cliente.generales}}; a usted respetuosamente digo:

Que, al amparo de la Ley N° 26662, Ley de Competencia Notarial en Asuntos No Contenciosos, **SOLICITO** se declare la sucesión intestada de quien en vida fue **{{causante_nombre}}**, identificado(a) con DNI N° {{causante_dni:dni}}, fallecido(a) el {{fecha_de_fallecimiento:fecha}} en {{lugar_de_fallecimiento}}, siendo su último domicilio {{último_domicilio}}.

**I. HEREDEROS**
{{herederos:parrafo}}

**II. FUNDAMENTOS**
El causante no otorgó testamento, según consta en el certificado negativo de testamento expedido por el Registro de Testamentos, y sus herederos son los indicados.

**POR LO EXPUESTO:**
A usted, señor Notario, pido tramitar la presente solicitud y, previas las publicaciones de ley, declarar herederos a los indicados e inscribir la sucesión en el Registro de Sucesiones Intestadas.

**ANEXOS:**
- 1-A Partida de defunción del causante.
- 1-B Partidas de nacimiento o matrimonio que acreditan el entroncamiento.
- 1-C Certificados negativos de testamento y de sucesión intestada.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Carta notarial de requerimiento de pago', 'Cartas notariales', 'Intimación de pago con plazo, antes de iniciar acciones legales.',
'>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}

<<**CARTA NOTARIAL**

<<Señor(a):
<<**{{destinatario_nombre}}**
<<{{destinatario_domicilio}}
<<Presente.-

<<**Asunto: Requerimiento de pago**

De mi consideración:

Por medio de la presente, en representación de **{{cliente.nombre}}**, me dirijo a usted para requerirle el pago de la suma de **S/ {{monto:moneda}} ({{monto:letras}})**, correspondiente a {{concepto_de_la_deuda}}, obligación vencida el {{fecha_de_vencimiento:fecha}}.

En tal sentido, le otorgamos un plazo de **{{días_para_pagar}} días calendario** contados desde la recepción de la presente para que cumpla con cancelar la deuda mediante {{forma_de_pago}}, bajo apercibimiento de iniciar las acciones legales correspondientes, con el consiguiente cobro de intereses, costas y costos.

Sin otro particular, quedo de usted.

<<Atentamente,



^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Carta notarial de resolución de contrato', 'Cartas notariales', 'Requerimiento de cumplimiento en 15 días bajo apercibimiento de resolución (art. 1429 CC).',
'>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}

<<**CARTA NOTARIAL**

<<Señor(a):
<<**{{destinatario_nombre}}**
<<{{destinatario_domicilio}}
<<Presente.-

<<**Asunto: Requerimiento de cumplimiento bajo apercibimiento de resolución**

De mi consideración:

Con fecha {{fecha_del_contrato:fecha}}, mi representado(a) **{{cliente.nombre}}** y usted celebraron un contrato de {{tipo_de_contrato}}, por el cual usted se obligó a {{obligación_incumplida}}.

A la fecha, usted no ha cumplido con dicha prestación. Por ello, al amparo del artículo 1429 del Código Civil, le **REQUERIMOS** para que, en un plazo no menor de **quince (15) días**, cumpla con la prestación a su cargo, bajo apercibimiento de que, vencido dicho plazo, el contrato quede **resuelto de pleno derecho**, sin perjuicio de la indemnización por los daños y perjuicios ocasionados.

<<Atentamente,



^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Solicitud de conciliación extrajudicial', 'Conciliación', 'Solicitud ante centro de conciliación (Ley 26872), requisito previo de muchas demandas.',
'>>**Sumilla: Solicito conciliación extrajudicial**

**SEÑOR DIRECTOR DEL CENTRO DE CONCILIACIÓN {{centro_de_conciliación}}:**

{{cliente.generales}}, con correo electrónico {{cliente.email}} y teléfono {{cliente.telefono}}; a usted respetuosamente digo:

Que, al amparo de la Ley N° 26872, Ley de Conciliación, y su reglamento, **SOLICITO** se invite a conciliar a **{{invitado_nombre}}**, identificado(a) con DNI N° {{invitado_dni:dni}}, con domicilio en {{invitado_domicilio}}, a fin de llegar a un acuerdo sobre lo siguiente:

**I. HECHOS QUE DIERON LUGAR AL CONFLICTO**
{{hechos:parrafo}}

**II. PRETENSIÓN**
{{pretensión:parrafo}}

**III. MONTO DE LA PRETENSIÓN**
S/ {{monto:moneda}} ({{monto:letras}}).

**POR LO EXPUESTO:**
A usted pido admitir la presente solicitud, designar conciliador y citar a las partes a audiencia.

**ANEXOS:**
- 1-A Copia de mi documento de identidad.
- 1-B Documentos relacionados con el conflicto.
- 1-C Copias de la solicitud para el invitado.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Recurso de reconsideración', 'Administrativo', 'Ante el mismo órgano que dictó el acto, con nueva prueba (TUO Ley 27444).',
'>>Expediente: {{expediente_administrativo}}
>>**Sumilla: Interpongo recurso de reconsideración**

**SEÑOR(A) {{autoridad}} DE {{entidad}}:**

{{cliente.generales}}, con domicilio para notificaciones en {{estudio.domicilio_procesal}}; a usted respetuosamente digo:

Que, habiendo sido notificado(a) el {{fecha_de_notificación:fecha}} con la {{resolución_impugnada}}, y encontrándome dentro del plazo de quince (15) días hábiles, interpongo **RECURSO DE RECONSIDERACIÓN** conforme a los artículos 218 y 219 del Texto Único Ordenado de la Ley N° 27444, Ley del Procedimiento Administrativo General, aprobado por Decreto Supremo N° 004-2019-JUS, a fin de que se deje sin efecto la resolución impugnada.

**I. FUNDAMENTOS DE HECHO**
{{fundamentos_de_hecho:parrafo}}

**II. NUEVA PRUEBA**
{{nueva_prueba:parrafo}}

**III. FUNDAMENTOS DE DERECHO**
{{fundamentos_de_derecho:parrafo}}

**POR LO EXPUESTO:**
Solicito declarar fundado el recurso y dejar sin efecto la resolución impugnada.

**ANEXOS:**
- 1-A Copia de mi documento de identidad.
- 1-B Copia de la resolución impugnada.
- 1-C Nueva prueba.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Recurso de apelación administrativa', 'Administrativo', 'Para que el superior jerárquico revise el acto (TUO Ley 27444).',
'>>Expediente: {{expediente_administrativo}}
>>**Sumilla: Interpongo recurso de apelación**

**SEÑOR(A) {{autoridad}} DE {{entidad}}:**

{{cliente.generales}}, con domicilio para notificaciones en {{estudio.domicilio_procesal}}; a usted respetuosamente digo:

Que, habiendo sido notificado(a) el {{fecha_de_notificación:fecha}} con la {{resolución_impugnada}}, dentro del plazo de quince (15) días hábiles interpongo **RECURSO DE APELACIÓN** conforme a los artículos 218 y 220 del Texto Único Ordenado de la Ley N° 27444, aprobado por Decreto Supremo N° 004-2019-JUS, a fin de que el superior jerárquico la **REVOQUE** y, reformándola, {{lo_que_se_pide}}.

**I. FUNDAMENTOS DE HECHO**
{{fundamentos_de_hecho:parrafo}}

**II. FUNDAMENTOS DE DERECHO**
{{fundamentos_de_derecho:parrafo}}

**POR LO EXPUESTO:**
Solicito conceder el recurso y elevar los actuados al superior jerárquico.

**ANEXOS:**
- 1-A Copia de mi documento de identidad.
- 1-B Copia de la resolución impugnada.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}



^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{abogado.nombre}}**
^^Abogado — {{abogado.colegiatura}}'),

('Solicitud de acceso a la información pública', 'Administrativo', 'Pedido de información a una entidad pública (Ley 27806).',
'>>**Sumilla: Solicito acceso a la información pública**

**SEÑOR(A) FUNCIONARIO(A) RESPONSABLE DE ACCESO A LA INFORMACIÓN PÚBLICA DE {{entidad}}:**

{{cliente.generales}}, con correo electrónico {{cliente.email}}; a usted respetuosamente digo:

Que, al amparo del artículo 2, inciso 5, de la Constitución Política del Perú y de la Ley N° 27806, Ley de Transparencia y Acceso a la Información Pública, **SOLICITO** se me proporcione la siguiente información:
{{información_solicitada:parrafo}}

La información solicitada deberá ser entregada mediante {{forma_de_entrega}}, asumiendo el costo de reproducción que corresponda.

**POR LO EXPUESTO:**
Solicito atender el presente pedido dentro del plazo de ley.
>>{{estudio.ciudad}}, {{fecha_escrito:fecha}}




^^…………………………………………
^^**{{cliente.nombre}}**'),

('Contrato de locación de servicios profesionales', 'Contratos', 'Contrato de patrocinio entre el estudio y el cliente (art. 1764 CC).',
'^^**CONTRATO DE LOCACIÓN DE SERVICIOS PROFESIONALES**

Conste por el presente documento el contrato de locación de servicios que celebran, de una parte, **{{cliente.nombre}}**, con {{cliente.identificacion}}, con domicilio en {{cliente.domicilio}}, a quien se denominará **EL COMITENTE**; y, de la otra parte, **{{estudio.nombre}}**, representado por {{abogado.nombre}}, abogado con registro {{abogado.colegiatura}}, con domicilio en {{estudio.domicilio_procesal}}, a quien se denominará **EL LOCADOR**; en los términos siguientes:

**PRIMERA.- OBJETO.** EL LOCADOR se obliga a prestar a EL COMITENTE, sin subordinación, los servicios profesionales de {{servicios:parrafo}}

**SEGUNDA.- HONORARIOS.** EL COMITENTE pagará a EL LOCADOR la suma de **S/ {{honorarios:moneda}} ({{honorarios:letras}})**, de la siguiente forma: {{forma_de_pago}}. Los gastos judiciales, tasas, aranceles y notariales son de cargo de EL COMITENTE.

**TERCERA.- PLAZO.** El servicio se presta desde la firma del presente contrato hasta {{plazo_del_servicio}}.

**CUARTA.- OBLIGACIONES.** EL LOCADOR informará periódicamente a EL COMITENTE del estado del encargo. EL COMITENTE entregará oportunamente la documentación e información que se le solicite.

**QUINTA.- CONFIDENCIALIDAD.** EL LOCADOR guardará reserva sobre la información que conozca con ocasión del servicio.

**SEXTA.- NATURALEZA.** El presente es un contrato de naturaleza civil, regido por los artículos 1764 y siguientes del Código Civil.

Firmado en dos ejemplares en {{estudio.ciudad}}, el {{fecha_escrito:fecha}}.




^^…………………………………………
^^**EL COMITENTE**




^^…………………………………………
^^**EL LOCADOR**'),

('Contrato de arrendamiento con allanamiento futuro', 'Contratos', 'Arrendamiento de inmueble con cláusula de allanamiento a futuro (Ley 30201).',
'^^**CONTRATO DE ARRENDAMIENTO DE INMUEBLE**

Conste por el presente documento el contrato de arrendamiento que celebran, de una parte, **{{arrendador_nombre}}**, identificado(a) con DNI N° {{arrendador_dni:dni}}, con domicilio en {{arrendador_domicilio}}, a quien se denominará **EL ARRENDADOR**; y, de la otra parte, **{{arrendatario_nombre}}**, identificado(a) con DNI N° {{arrendatario_dni:dni}}, con domicilio en {{arrendatario_domicilio}}, a quien se denominará **EL ARRENDATARIO**; en los términos siguientes:

**PRIMERA.- OBJETO.** EL ARRENDADOR da en arrendamiento a EL ARRENDATARIO el inmueble ubicado en **{{dirección_del_inmueble}}**, inscrito en la Partida Electrónica N° {{partida_electrónica}}, para ser destinado a {{uso}}.

**SEGUNDA.- RENTA.** La renta mensual es de **S/ {{renta:moneda}} ({{renta:letras}})**, pagadera por adelantado los días {{día_de_pago}} de cada mes mediante {{forma_de_pago}}.

**TERCERA.- GARANTÍA.** EL ARRENDATARIO entrega en garantía la suma de S/ {{garantía:moneda}}, que será devuelta al término del contrato, previa verificación del estado del inmueble y de los servicios.

**CUARTA.- PLAZO.** El plazo del arrendamiento es de {{plazo}}, desde el {{fecha_de_inicio:fecha}} hasta el {{fecha_de_término:fecha}}.

**QUINTA.- SERVICIOS.** Los servicios de luz, agua, gas y arbitrios son de cargo de EL ARRENDATARIO.

**SEXTA.- CLÁUSULA DE ALLANAMIENTO A FUTURO.** EL ARRENDATARIO se allana desde ya a la demanda judicial para desocupar el inmueble por las causales de vencimiento del contrato o de incumplimiento del pago de la renta de dos meses y quince días, de conformidad con el artículo 594 del Código Procesal Civil, modificado por la Ley N° 30201.

**SÉTIMA.- PROHIBICIONES.** EL ARRENDATARIO no podrá subarrendar ni ceder su posición contractual sin autorización escrita de EL ARRENDADOR.

**OCTAVA.- JURISDICCIÓN.** Las partes se someten a la competencia de los jueces de {{estudio.ciudad}}.

Firmado en dos ejemplares en {{estudio.ciudad}}, el {{fecha_escrito:fecha}}.




^^…………………………………………
^^**EL ARRENDADOR**




^^…………………………………………
^^**EL ARRENDATARIO**'),

('Transacción extrajudicial', 'Contratos', 'Acuerdo con concesiones recíprocas para poner fin a un conflicto (art. 1302 CC).',
'^^**TRANSACCIÓN EXTRAJUDICIAL**

Conste por el presente documento la transacción extrajudicial que celebran, de una parte, **{{cliente.nombre}}**, con {{cliente.identificacion}}, con domicilio en {{cliente.domicilio}}; y, de la otra, **{{otra_parte_nombre}}**, identificado(a) con DNI N° {{otra_parte_dni:dni}}, con domicilio en {{otra_parte_domicilio}}; en los términos siguientes:

**PRIMERA.- ANTECEDENTES.** {{antecedentes:parrafo}}

**SEGUNDA.- CONCESIONES RECÍPROCAS.** Con el fin de poner término al asunto dudoso o litigioso, y de conformidad con el artículo 1302 del Código Civil, las partes acuerdan: {{concesiones:parrafo}}

**TERCERA.- PAGO.** {{otra_parte_nombre}} pagará la suma de **S/ {{monto:moneda}} ({{monto:letras}})** en la forma siguiente: {{forma_de_pago}}.

**CUARTA.- EFECTOS.** La presente transacción tiene el valor de cosa juzgada. Cumplidas las prestaciones, las partes declaran no tener nada más que reclamarse por los hechos descritos.

Firmado en dos ejemplares en {{estudio.ciudad}}, el {{fecha_escrito:fecha}}.




^^…………………………………………
^^**{{cliente.nombre}}**




^^…………………………………………
^^**{{otra_parte_nombre}}**');
