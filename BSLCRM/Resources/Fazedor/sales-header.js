// Cadastro da equipe usado na escolha do responsável pelo orçamento.
(() => {
  const PERSON_KEY = 'bsl_sales_person';
  const MEMBERS = Object.freeze(['Ariel', 'Arthur', 'Cleber', 'Danrlei', 'Edevelton', 'Elvis', 'Ezequiel', 'Gustavo', 'Jean', 'Kauan', 'Osnir', 'William']);
  const normalize = name => String(name).normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim().toLowerCase();
  const match = name => MEMBERS.find(member => normalize(member) === normalize(name)) || '';
  function get() {
    try {
      return match(document.getElementById('sellerName')?.value || '')
        || match(localStorage.getItem('bsl_seller_name') || '')
        || match(localStorage.getItem(PERSON_KEY) || '');
    } catch (_) { return ''; }
  }
  function set(value) {
    const member = match(value);
    try { member ? localStorage.setItem(PERSON_KEY, member) : localStorage.removeItem(PERSON_KEY); } catch (_) {}
  }
  window.BSLSalesTeam = { members: MEMBERS, match, get, set };
})();
