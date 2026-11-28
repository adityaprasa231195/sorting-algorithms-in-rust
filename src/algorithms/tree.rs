use crate::algorithms::SortError;

pub struct TreeNode {
    pub value: i64,
    pub count: usize,
    pub left: Option<Box<TreeNode>>,
    pub right: Option<Box<TreeNode>>,
}

impl TreeNode {
    #[inline]
    pub fn new(value: i64) -> Self {
        TreeNode {
            value,
            count: 1,
            left: None,
            right: None,
        }
    }
}

pub fn tree_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    let mut root: Option<Box<TreeNode>> = None;

    for &val in arr.iter() {
        insert_into_bst(&mut root, val);
    }

    let mut write_idx = 0;
    let mut stack: Vec<Box<TreeNode>> = Vec::with_capacity(32);
    let mut curr = root;

    while curr.is_some() || !stack.is_empty() {
        while let Some(mut node) = curr {
            curr = node.left.take();
            stack.push(node);
        }

        if let Some(node) = stack.pop() {
            for _ in 0..node.count {
                arr[write_idx] = node.value;
                write_idx += 1;
            }
            curr = node.right;
        }
    }

    Ok(())
}

fn insert_into_bst(root: &mut Option<Box<TreeNode>>, val: i64) {
    if root.is_none() {
        *root = Some(Box::new(TreeNode::new(val)));
        return;
    }

    let mut curr = root.as_mut().unwrap();
    loop {
        if val == curr.value {
            curr.count += 1;
            return;
        } else if val < curr.value {
            if curr.left.is_none() {
                curr.left = Some(Box::new(TreeNode::new(val)));
                return;
            }
            curr = curr.left.as_mut().unwrap();
        } else {
            if curr.right.is_none() {
                curr.right = Some(Box::new(TreeNode::new(val)));
                return;
            }
            curr = curr.right.as_mut().unwrap();
        }
    }
}
