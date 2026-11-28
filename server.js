const express = require('express');

const app = express();
const PORT = 3000;

// [FLUXO] Faz o servidor entender o JSON que chega no corpo (body) das requisições
app.use(express.json());

// Dados em memória (somem quando o servidor é desligado)
let clientes = [];
let agendamentos = [];
let proximoClienteId = 1;
let proximoAgendamentoId = 1;

const STATUS_VALIDOS = ['AGENDADO', 'CONCLUIDO', 'CANCELADO'];

// [TRANSF] Devolve a lista de campos obrigatórios que estão faltando (ou vazios)
function camposFaltando(body, campos) {
  return campos.filter(
    (c) => body[c] === undefined || body[c] === null || String(body[c]).trim() === ''
  );
}

// [TRANSF] Busca um cliente convertendo o ID da URL para número
function buscarCliente(id) {
  return clientes.find((c) => c.id === Number(id));
}

// [TRANSF] Busca um agendamento convertendo o ID da URL para número
function buscarAgendamento(id) {
  return agendamentos.find((a) => a.id === Number(id));
}

// [ERRO] Valida se o status informado está fora da lista permitida
function statusInvalido(status) {
  return status !== undefined && !STATUS_VALIDOS.includes(String(status).toUpperCase());
}

// [ERRO] Padroniza resposta HTTP 400 (Erro de validação/requisição)
function erro400(res, mensagem) {
  return res.status(400).json({ erro: mensagem });
}

// [ERRO] Padroniza resposta HTTP 404 (Recurso não encontrado)
function erro404(res, mensagem) {
  return res.status(404).json({ erro: mensagem });
}

// ===================== CLIENTES =====================
// [FLUXO] Entrada GET para listar clientes (com filtro opcional ?nome=)
app.get('/clientes', (req, res) => {
  // [FLUXO] Extrai parâmetro de consulta da URL
  const { nome } = req.query;
  let resultado = clientes;

  if (nome) {
    // [TRANSF] Normaliza strings para minúsculas e filtra por correspondência parcial
    resultado = resultado.filter((c) =>
      c.nome.toLowerCase().includes(String(nome).toLowerCase())
    );
  }

  // [FLUXO] Retorna lista resultante em JSON
  res.status(200).json(resultado);
});

// [FLUXO] Entrada GET para buscar cliente por ID
app.get('/clientes/:id', (req, res) => {
  const cliente = buscarCliente(req.params.id);
  // [ERRO] Interrompe caso o cliente não exista (404)
  if (!cliente) return erro404(res, 'Cliente não encontrado');
  // [FLUXO] Retorna o registro encontrado
  res.status(200).json(cliente);
});

// [FLUXO] Entrada POST para cadastrar novo cliente
app.post('/clientes', (req, res) => {
  // [FLUXO] Lê o payload JSON recebido
  const body = req.body || {};
  const faltando = camposFaltando(body, ['nome', 'telefone']);
  // [ERRO] Bloqueia criação se campos obrigatórios estiverem ausentes (400)
  if (faltando.length > 0) {
    return erro400(res, `Campo(s) obrigatório(s) ausente(s): ${faltando.join(', ')}`);
  }

  // [TRANSF] Estrutura o novo registro e incrementa o ID
  const novo = {
    id: proximoClienteId++,
    nome: body.nome,
    telefone: body.telefone,
    email: body.email || null,
  };
  clientes.push(novo);
  // [FLUXO] Retorna recurso criado (HTTP 201)
  res.status(201).json(novo);
});

// [FLUXO] Entrada PUT para substituição completa de cliente
app.put('/clientes/:id', (req, res) => {
  const cliente = buscarCliente(req.params.id);
  // [ERRO] Falha se o cliente alvo não existir (404)
  if (!cliente) return erro404(res, 'Cliente não encontrado');

  // [FLUXO] Lê o payload enviado
  const body = req.body || {};
  const faltando = camposFaltando(body, ['nome', 'telefone']);
  // [ERRO] Valida obrigatoriedade de nome e telefone (400)
  if (faltando.length > 0) {
    return erro400(res, `Campo(s) obrigatório(s) ausente(s): ${faltando.join(', ')}`);
  }

  // [TRANSF] Atualiza todos os atributos do cliente
  cliente.nome = body.nome;
  cliente.telefone = body.telefone;
  cliente.email = body.email || null;
  // [FLUXO] Devolve o cliente atualizado
  res.status(200).json(cliente);
});

// [FLUXO] Entrada PATCH para atualização parcial de cliente
app.patch('/clientes/:id', (req, res) => {
  const cliente = buscarCliente(req.params.id);
  // [ERRO] Falha se o cliente não for localizado (404)
  if (!cliente) return erro404(res, 'Cliente não encontrado');

  // [FLUXO] Lê os campos parciais do body
  const body = req.body || {};
  // [TRANSF] Filtra propriedades enviadas com strings vazias
  const vazios = ['nome', 'telefone'].filter(
    (c) => body[c] !== undefined && String(body[c]).trim() === ''
  );
  // [ERRO] Impede limpeza indevida de campos obrigatórios (400)
  if (vazios.length > 0) {
    return erro400(res, `Campo(s) não podem ficar vazios: ${vazios.join(', ')}`);
  }

  // [TRANSF] Aplica alteração apenas nos campos definidos
  ['nome', 'telefone', 'email'].forEach((c) => {
    if (body[c] !== undefined) cliente[c] = body[c];
  });
  // [FLUXO] Devolve o cliente atualizado
  res.status(200).json(cliente);
});

// [FLUXO] Entrada DELETE para remover cliente por ID
app.delete('/clientes/:id', (req, res) => {
  // [TRANSF] Converte ID e localiza índice no array
  const indice = clientes.findIndex((c) => c.id === Number(req.params.id));
  // [ERRO] Retorna 404 se o ID não existir
  if (indice === -1) return erro404(res, 'Cliente não encontrado');

  // [TRANSF] Remove o registro da memória
  const removido = clientes.splice(indice, 1)[0];
  // [FLUXO] Confirma remoção na resposta
  res.status(200).json({ mensagem: 'Cliente removido com sucesso', cliente: removido });
});

// ===================== AGENDAMENTOS =====================
const CAMPOS_AGENDAMENTO = ['clienteId', 'nomePet', 'especie', 'servico', 'data', 'horario'];

// [FLUXO] Entrada GET para listar agendamentos (filtros ?status= e ?servico=)
app.get('/agendamentos', (req, res) => {
  // [FLUXO] Captura parâmetros da query string
  const { status, servico } = req.query;
  let resultado = agendamentos;

  if (status) {
    // [TRANSF] Padroniza status em maiúsculas para filtrar
    resultado = resultado.filter((a) => a.status === String(status).toUpperCase());
  }
  if (servico) {
    // [TRANSF] Padroniza serviço em minúsculas e filtra por substring
    resultado = resultado.filter((a) =>
      a.servico.toLowerCase().includes(String(servico).toLowerCase())
    );
  }

  // [FLUXO] Retorna lista filtrada
  res.status(200).json(resultado);
});

// [FLUXO] Entrada GET para buscar agendamento por ID
app.get('/agendamentos/:id', (req, res) => {
  const agendamento = buscarAgendamento(req.params.id);
  // [ERRO] Retorna 404 se não encontrado
  if (!agendamento) return erro404(res, 'Agendamento não encontrado');
  // [FLUXO] Retorna o agendamento localizado
  res.status(200).json(agendamento);
});

// [FLUXO] Entrada POST para criar agendamento
app.post('/agendamentos', (req, res) => {
  // [FLUXO] Lê payload do agendamento
  const body = req.body || {};
  const faltando = camposFaltando(body, CAMPOS_AGENDAMENTO);
  // [ERRO] Valida presença de todos os campos obrigatórios (400)
  if (faltando.length > 0) {
    return erro400(res, `Campo(s) obrigatório(s) ausente(s): ${faltando.join(', ')}`);
  }
  // [ERRO] Valida domínio do status (400)
  if (statusInvalido(body.status)) {
    return erro400(res, 'Status inválido. Use: AGENDADO, CONCLUIDO ou CANCELADO');
  }
  // [ERRO] Valida chave estrangeira: clienteId precisa existir (404)
  if (!buscarCliente(body.clienteId)) {
    return erro404(res, 'Cliente não encontrado para o clienteId informado');
  }

  // [TRANSF] Converte clienteId para Number, normaliza status e monta objeto
  const novo = {
    id: proximoAgendamentoId++,
    clienteId: Number(body.clienteId),
    nomePet: body.nomePet,
    especie: body.especie,
    servico: body.servico,
    data: body.data,
    horario: body.horario,
    status: body.status ? String(body.status).toUpperCase() : 'AGENDADO',
  };
  agendamentos.push(novo);
  // [FLUXO] Retorna agendamento criado (HTTP 201)
  res.status(201).json(novo);
});

// [FLUXO] Entrada PUT para substituição completa de agendamento
app.put('/agendamentos/:id', (req, res) => {
  const agendamento = buscarAgendamento(req.params.id);
  // [ERRO] Verifica existência do agendamento (404)
  if (!agendamento) return erro404(res, 'Agendamento não encontrado');

  // [FLUXO] Lê payload da requisição
  const body = req.body || {};
  const faltando = camposFaltando(body, CAMPOS_AGENDAMENTO);
  // [ERRO] Valida campos obrigatórios (400)
  if (faltando.length > 0) {
    return erro400(res, `Campo(s) obrigatório(s) ausente(s): ${faltando.join(', ')}`);
  }
  // [ERRO] Valida status permitido (400)
  if (statusInvalido(body.status)) {
    return erro400(res, 'Status inválido. Use: AGENDADO, CONCLUIDO ou CANCELADO');
  }
  // [ERRO] Valida existência do cliente vinculado (404)
  if (!buscarCliente(body.clienteId)) {
    return erro404(res, 'Cliente não encontrado para o clienteId informado');
  }

  // [TRANSF] Sobrescreve e normaliza todos os campos do agendamento
  agendamento.clienteId = Number(body.clienteId);
  agendamento.nomePet = body.nomePet;
  agendamento.especie = body.especie;
  agendamento.servico = body.servico;
  agendamento.data = body.data;
  agendamento.horario = body.horario;
  agendamento.status = body.status ? String(body.status).toUpperCase() : agendamento.status;
  // [FLUXO] Retorna agendamento atualizado
  res.status(200).json(agendamento);
});

// [FLUXO] Entrada PATCH para atualização parcial de agendamento
app.patch('/agendamentos/:id', (req, res) => {
  const agendamento = buscarAgendamento(req.params.id);
  // [ERRO] Verifica se o agendamento existe (404)
  if (!agendamento) return erro404(res, 'Agendamento não encontrado');

  // [FLUXO] Lê payload parcial
  const body = req.body || {};
  // [TRANSF] Detecta campos obrigatórios enviados vazios
  const vazios = CAMPOS_AGENDAMENTO.filter(
    (c) => body[c] !== undefined && String(body[c]).trim() === ''
  );
  // [ERRO] Bloqueia campos vazios (400)
  if (vazios.length > 0) {
    return erro400(res, `Campo(s) não podem ficar vazios: ${vazios.join(', ')}`);
  }
  // [ERRO] Valida domínio do status se enviado (400)
  if (statusInvalido(body.status)) {
    return erro400(res, 'Status inválido. Use: AGENDADO, CONCLUIDO ou CANCELADO');
  }
  // [ERRO] Valida integridade referencial caso clienteId seja alterado (404)
  if (body.clienteId !== undefined && !buscarCliente(body.clienteId)) {
    return erro404(res, 'Cliente não encontrado para o clienteId informado');
  }

  // [TRANSF] Atualiza parcialmente e faz parsing numérico de clienteId
  CAMPOS_AGENDAMENTO.forEach((c) => {
    if (body[c] !== undefined) {
      agendamento[c] = c === 'clienteId' ? Number(body[c]) : body[c];
    }
  });
  // [TRANSF] Normaliza status para maiúsculas se enviado
  if (body.status !== undefined) agendamento.status = String(body.status).toUpperCase();
  // [FLUXO] Retorna agendamento atualizado
  res.status(200).json(agendamento);
});

// [FLUXO] Entrada DELETE para remover agendamento por ID
app.delete('/agendamentos/:id', (req, res) => {
  // [TRANSF] Localiza índice pelo ID numérico
  const indice = agendamentos.findIndex((a) => a.id === Number(req.params.id));
  // [ERRO] Retorna 404 caso o agendamento não exista
  if (indice === -1) return erro404(res, 'Agendamento não encontrado');

  // [TRANSF] Remove o registro da memória
  const removido = agendamentos.splice(indice, 1)[0];
  // [FLUXO] Retorna confirmação da exclusão
  res.status(200).json({ mensagem: 'Agendamento removido com sucesso', agendamento: removido });
});

// =========================================================
// DASHBOARD ANALÍTICO (BÔNUS DATA SCIENCE - /api/v1/dashboard)
// =========================================================
app.get('/api/v1/dashboard', (req, res) => {
  // [FLUXO] Recebe requisição de métricas consolidadas da base em memória
  if (!Array.isArray(clientes) || !Array.isArray(agendamentos)) {
    // [ERRO] Falha interna caso os arrays de dados não estejam inicializados
    return res.status(500).json({ erro: 'Estruturas de dados indisponíveis.' });
  }

  // [TRANSF] Agrega totais gerais, contagem por status e distribuição por espécie
  const porStatus = {
    AGENDADO: agendamentos.filter((a) => a.status === 'AGENDADO').length,
    CONCLUIDO: agendamentos.filter((a) => a.status === 'CONCLUIDO').length,
    CANCELADO: agendamentos.filter((a) => a.status === 'CANCELADO').length
  };

  const porEspecie = agendamentos.reduce((acc, item) => {
    const chave = (item.especie || 'NAO_INFORMADO').toUpperCase();
    acc[chave] = (acc[chave] || 0) + 1;
    return acc;
  }, {});

  // [FLUXO] Retorna payload analítico estruturado em JSON
  return res.status(200).json({
    geradoEm: new Date().toISOString(),
    resumo: {
      totalClientes: clientes.length,
      totalAgendamentos: agendamentos.length
    },
    agendamentosPorStatus: porStatus,
    agendamentosPorEspecie: porEspecie
  });
});

// [FLUXO] Inicializa o servidor HTTP na porta definida
app.listen(PORT, () => {
  console.log(`Servidor rodando em http://localhost:${PORT}`);
});
